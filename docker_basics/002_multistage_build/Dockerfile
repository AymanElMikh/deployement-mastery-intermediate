# ─── STAGE 1: builder ────────────────────────────────────────────────────────
# Full Python image so we have gcc and other compilers for native packages
FROM python:3.12 AS builder

WORKDIR /build

# Install system-level build dependencies for psycopg2 and similar packages
# libpq-dev: Postgres client headers needed to compile psycopg2
# build-essential: gcc, make, etc.
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libpq-dev \
  && rm -rf /var/lib/apt/lists/*

# Install Python dependencies into a specific prefix so they're easy to copy
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt


# ─── STAGE 2: runtime ────────────────────────────────────────────────────────
# Slim image — no compilers, no build tools, no bloat
FROM python:3.12-slim AS runtime

WORKDIR /app

# Install ONLY the runtime system library for psycopg2 (not the dev headers)
# libpq5 is the shared object that psycopg2 links against at runtime
# It's ~500KB vs libpq-dev's ~5MB
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq5 \
  && rm -rf /var/lib/apt/lists/*

# Copy the compiled Python packages from the builder stage
# Only the final artifacts come here — no gcc, no headers
COPY --from=builder /install /usr/local

# Copy application source code
COPY . .

# Create non-root user and set ownership
RUN useradd -m appuser && chown -R appuser /app
USER appuser

EXPOSE 8000

CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
