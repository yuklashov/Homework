#!/usr/bin/env python3
# coding=utf-8
import argparse
import os
import pika


def main():
    parser = argparse.ArgumentParser(description="RabbitMQ test consumer (SYSDB-62)")
    parser.add_argument("--host", default=os.getenv("RMQ_HOST", "localhost"), help="RabbitMQ host/IP")
    parser.add_argument("--port", type=int, default=int(os.getenv("RMQ_PORT", "5672")))
    parser.add_argument("--user", default=os.getenv("RMQ_USER", "guest"))
    parser.add_argument("--password", default=os.getenv("RMQ_PASS", "guest"))
    parser.add_argument("--queue", default="hello")
    parser.add_argument(
        "--max-messages",
        type=int,
        default=0,
        help="Stop after N messages (0 = run continuously until Ctrl+C)",
    )
    args = parser.parse_args()

    credentials = pika.PlainCredentials(args.user, args.password)
    params = pika.ConnectionParameters(host=args.host, port=args.port, credentials=credentials)

    connection = pika.BlockingConnection(params)
    channel = connection.channel()
    channel.queue_declare(queue=args.queue, durable=True)

    received = 0

    def callback(ch, method, properties, body):
        nonlocal received
        received += 1
        print(f" [x] Received {body!r} from {args.host} (queue={args.queue!r})")
        if args.max_messages and received >= args.max_messages:
            ch.stop_consuming()

    print(f" [*] Waiting for messages on {args.host} queue={args.queue!r}. To exit press CTRL+C")
    channel.basic_consume(queue=args.queue, on_message_callback=callback, auto_ack=True)
    try:
        channel.start_consuming()
    except KeyboardInterrupt:
        channel.stop_consuming()
    finally:
        connection.close()


if __name__ == "__main__":
    main()
