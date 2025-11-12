#!/bin/bash

# HTTPD Launch Script
# This script starts the nginx web server

# Check if nginx binary exists
if ! command -v nginx &> /dev/null; then
    echo "Error: nginx command not found"
    echo "Please install nginx"
    exit 1
fi
# Print all files under /usr/share/nginx/html in a tidy format
echo "========================================="
echo "Files in /usr/share/nginx/html:"
echo "========================================="
if command -v tree &> /dev/null; then
    tree -F /usr/share/nginx/html
else
    # Fallback to find with nice formatting
    find /usr/share/nginx/html -print | sed -e "s;/usr/share/nginx/html;.;g;s;[^/]*\/;|__;g;s;__|; |;g"
fi
echo "========================================="

# Start nginx
nginx

# Check if nginx started successfully
while true; do
    sleep 5
    if pgrep -x nginx > /dev/null; then
        echo "nginx running pid=$(pgrep -x nginx | head -1)"
    else
        echo "Error: Failed to start nginx"
        exit 1
    fi
done
