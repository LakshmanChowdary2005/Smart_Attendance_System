# ─────────────────────────────────────────────
# Stage 1: Builder — install deps in isolation
# ─────────────────────────────────────────────
FROM python:3.10-slim AS builder

WORKDIR /app

# Install system dependencies needed to compile some Python packages
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc \
    && rm -rf /var/lib/apt/lists/*

# Copy and install Python dependencies
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# ─────────────────────────────────────────────
# Stage 2: Runtime — lean final image
# ─────────────────────────────────────────────
FROM python:3.10-slim

WORKDIR /app

# Copy installed packages from builder
COPY --from=builder /install /usr/local

# Copy application source (exclude unnecessary files via .dockerignore)
COPY . .

# Create a non-root user for security
RUN useradd -m appuser && chown -R appuser:appuser /app
USER appuser

# Expose Flask port
EXPOSE 5000

# Health check so Docker/Jenkins knows the app is live
HEALTHCHECK --interval=30s --timeout=10s --start-period=15s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:5000')" || exit 1

# Use gunicorn for production (falls back to Flask dev server if not installed)
CMD ["sh", "-c", "gunicorn --bind 0.0.0.0:5000 --workers 2 app:app 2>/dev/null || python app.py"]
