# Runtime image of praktikum-ssh-deploy.
# On the course VM this file is built by `sudo deploy-app`; locally by `docker compose up --build`.
FROM python:3.13-alpine

WORKDIR /app

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY main.py storage.py ./

# Never run the app as root inside the container.
# /data holds the text files (see storage.py); locally a named volume, on the VM ~/data.
RUN adduser -D -H app \
    && mkdir /data \
    && chown app /data
USER app

EXPOSE 8000
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
