FROM python:3.12-slim

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY quote_desk ./quote_desk

RUN useradd --create-home --uid 10001 appuser && mkdir /app/data && chown 10001 /app/data
# Numeric, so Kubernetes can verify runAsNonRoot without reading /etc/passwd.
USER 10001

ENV PYTHONPATH=/app \
    PYTHONDONTWRITEBYTECODE=1
# SQLite in /app/data by default; the Helm chart sets POSTGRES_HOST to use the cluster's Postgres.
ENV QUOTE_DESK_DATA=/app/data
EXPOSE 8501
CMD ["streamlit", "run", "quote_desk/app.py", "--server.port=8501", "--server.address=0.0.0.0", "--server.headless=true"]
