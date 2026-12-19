#!/usr/bin/env python3
# coding=utf-8
import argparse
import os
import pika


def main():
    parser = argparse.ArgumentParser(description="RabbitMQ test producer (SYSDB-62)")
    parser.add_argument("--host", default=os.getenv("RMQ_HOST", "localhost"), help="RabbitMQ host/IP")
    parser.add_argument("--port", type=int, default=int(os.getenv("RMQ_PORT", "5672")))
    parser.add_argument("--user", default=os.getenv("RMQ_USER", "guest"))
    parser.add_argument("--password", default=os.getenv("RMQ_PASS", "guest"))
    parser.add_argument("--queue", default="hello")
    parser.add_argument("--message", default="Hello Netology!")
    parser.add_argument("--count", type=int, default=1)
    args = parser.parse_args()

    credentials = pika.PlainCredentials(args.user, args.password)
    params = pika.ConnectionParameters(host=args.host, port=args.port, credentials=credentials)

    connection = pika.BlockingConnection(params)
    channel = connection.channel()
    channel.queue_declare(queue=args.queue, durable=True)

    for idx in range(1, args.count + 1):
        body = args.message if args.count == 1 else f"{args.message} #{idx}"
        channel.basic_publish(
            exchange="",
            routing_key=args.queue,
            body=body.encode("utf-8"),
            properties=pika.BasicProperties(delivery_mode=2),
        )
        print(f" [x] Sent {body!r} to {args.host} queue={args.queue!r}")

    connection.close()


if __name__ == "__main__":
    main()
