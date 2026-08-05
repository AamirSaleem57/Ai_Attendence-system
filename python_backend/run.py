"""
Development runner. For production, use:
    gunicorn app.main:app --worker-class uvicorn.workers.UvicornWorker --bind 0.0.0.0:8000 --workers 4
"""
import argparse
import uvicorn
import os

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Run the AI Attendance API server")
    parser.add_argument("--host", default="0.0.0.0", help="Bind address")
    parser.add_argument("--port", type=int, default=8000, help="Bind port")
    parser.add_argument("--reload", action="store_true", default=True, help="Auto-reload on changes")
    parser.add_argument("--workers", type=int, default=1, help="Number of worker processes")
    parser.add_argument("--prod", action="store_true", help="Production mode (no reload, 4 workers)")
    args = parser.parse_args()

    from app.core.config import settings as _cfg

    if args.prod:
        args.reload = False
        args.workers = args.workers or 4

    ssl_on = _cfg.SSL_ENABLED
    proto = "https" if ssl_on else "http"
    print("=" * 50)
    print("Enterprise AI Smart University Attendance Backend")
    print(f"API Documentation: {proto}://{args.host}:{args.port}/docs")
    if ssl_on:
        print(f"SSL mode: {_cfg.SSL_CERTFILE}, {_cfg.SSL_KEYFILE}")
    print(f"Workers: {args.workers}")
    print("=" * 50)

    kwargs = dict(
        host=args.host,
        port=args.port,
        reload=args.reload,
        workers=args.workers,
    )
    if ssl_on:
        kwargs["ssl_certfile"] = _cfg.SSL_CERTFILE
        kwargs["ssl_keyfile"] = _cfg.SSL_KEYFILE

    uvicorn.run("app.main:app", **kwargs)
