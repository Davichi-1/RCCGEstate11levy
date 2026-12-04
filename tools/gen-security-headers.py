#!/usr/bin/env python3
"""Generate the nginx security-headers snippet for the levy portal.

- Hashes every inline <script> in index.html so the CSP allows exactly that code.
- Reads the Supabase URL from config.js so connect-src stays in sync.
- --mode report-only (default) only logs violations in the browser console;
  --mode enforce blocks them.
"""
import argparse
import base64
import hashlib
import re
import sys

# The QR scanner loads this one pinned file at runtime.
JSQR = "https://cdnjs.cloudflare.com/ajax/libs/jsQR/1.4.0/jsQR.min.js"


def sha256_b64(text: str) -> str:
    digest = hashlib.sha256(text.replace("\r\n", "\n").replace("\r", "\n").encode("utf-8")).digest()
    return "sha256-" + base64.b64encode(digest).decode()


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--index", required=True)
    ap.add_argument("--config", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--mode", choices=["report-only", "enforce"], default="report-only")
    a = ap.parse_args()

    # Read as bytes: newline translation would change the hash.
    html = open(a.index, "rb").read().decode("utf-8")
    cfg = open(a.config, "rb").read().decode("utf-8")

    scripts = re.findall(r"<script(?![^>]*\bsrc\s*=)[^>]*>(.*?)</script>", html, re.S | re.I)
    hashes = [sha256_b64(s) for s in scripts if s.strip()]
    if not hashes:
        sys.exit("ERROR: no inline scripts found in index.html")

    m = re.search(r"SUPABASE_URL\s*:\s*['\"](https://[^'\"]+)['\"]", cfg)
    supabase = m.group(1) if m else "https://*.supabase.co"

    csp = "; ".join([
        "default-src 'self'",
        "script-src 'self' " + " ".join("'%s'" % h for h in hashes) + " " + JSQR,
        "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com",
        "font-src https://fonts.gstatic.com",
        "img-src 'self' data: blob:",
        "connect-src 'self' " + supabase,
        "object-src 'none'",
        "base-uri 'self'",
        "form-action 'self'",
        "frame-ancestors 'none'",
    ])
    csp_name = "Content-Security-Policy" if a.mode == "enforce" else "Content-Security-Policy-Report-Only"

    headers = [
        ("X-Content-Type-Options", "nosniff"),
        ("X-Frame-Options", "DENY"),
        ("Referrer-Policy", "strict-origin-when-cross-origin"),
        ("Permissions-Policy", "camera=(self), microphone=(), geolocation=()"),
        ("Strict-Transport-Security", "max-age=31536000"),
        ("Cross-Origin-Opener-Policy", "same-origin"),
        (csp_name, csp),
    ]
    with open(a.out, "w", encoding="utf-8") as f:
        for k, v in headers:
            f.write('add_header %s "%s" always;\n' % (k, v))
    print("wrote %s (%d script hash(es), mode=%s)" % (a.out, len(hashes), a.mode))


if __name__ == "__main__":
    main()
