FROM python:3.12-slim

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY lead_radar ./lead_radar

# Run as a non-root user, as most Kubernetes clusters expect.
RUN useradd --create-home --uid 10001 appuser
# Numeric, so Kubernetes can verify runAsNonRoot without reading /etc/passwd.
USER 10001

ENV PYTHONPATH=/app \
    PYTHONDONTWRITEBYTECODE=1
EXPOSE 8501
CMD ["streamlit", "run", "lead_radar/app.py", "--server.port=8501", "--server.address=0.0.0.0", "--server.headless=true"]
