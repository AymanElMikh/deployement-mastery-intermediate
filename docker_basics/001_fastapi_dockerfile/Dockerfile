FROM python:3.12-slim

# Set working directory inside the container
WORKDIR /app

# Copy dependency list FIRST — this layer is cached until requirements.txt changes
# Rebuilding only happens when deps actually change, not on every code edit
COPY requirements.txt .

# Install dependencies
# --no-cache-dir: skip pip's local cache (useless in Docker, just wastes space)
RUN pip install --no-cache-dir -r requirements.txt

# Copy application source code AFTER installing deps (cache-friendly order)
COPY . .

# Create a non-root user and transfer ownership of /app
# Running as root is a security risk — if the app is compromised, attacker gets root
RUN useradd -m appuser && chown -R appuser /app

# Switch to the non-root user for all subsequent instructions and at runtime
USER appuser

# Document that the container listens on port 8000 (informational — does not publish the port)
EXPOSE 8000

# Start the FastAPI app with Uvicorn
# --host 0.0.0.0 is REQUIRED — default 127.0.0.1 is only reachable inside the container
# --port 8000 matches the EXPOSE above
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
