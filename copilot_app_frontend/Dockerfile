FROM nginx:alpine

# Install curl for health checks
RUN apk add --no-cache curl

# Copy nginx configuration
COPY nginx.conf /etc/nginx/conf.d/default.conf

# Copy pre-built web output instead of building inside Docker
COPY build/web /usr/share/nginx/html

# Create logs directory
RUN mkdir -p /var/log/nginx

# Expose port
EXPOSE 3001

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:3001/ || exit 1

CMD ["nginx", "-g", "daemon off;"]

