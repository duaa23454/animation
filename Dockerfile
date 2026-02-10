FROM php:8.2-apache

# Set working directory
WORKDIR /var/www/html

# Install system dependencies
RUN apt-get update && apt-get install -y \
    git \
    curl \
    libpng-dev \
    libonig-dev \
    libxml2-dev \
    zip \
    unzip \
    npm \
    && rm -rf /var/lib/apt/lists/*

# Install PHP extensions
RUN docker-php-ext-install pdo_mysql mbstring exif pcntl bcmath gd

# Install Composer
RUN curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer

# Copy application files
COPY . .

# Remove existing caches
RUN rm -rf bootstrap/cache/* storage/framework/cache/data/* 2>/dev/null || true

# Install PHP dependencies
RUN composer install --no-dev --optimize-autoloader --no-interaction

# Install and build frontend assets
RUN npm install
RUN npm run build

# Remove dev dependencies after build to reduce image size
RUN npm prune --production

# Create and set up database
RUN mkdir -p storage/logs storage/framework/{cache,sessions,views}
RUN touch /tmp/database.sqlite && chmod 666 /tmp/database.sqlite

# Clear caches before regenerating
RUN php artisan config:clear || true
RUN php artisan route:clear || true  
RUN php artisan cache:clear || true

# Run migrations
RUN php artisan migrate --force --no-interaction --quiet 2>&1 || echo "Migrations skipped"

# Cache configuration
RUN php artisan config:cache --quiet
RUN php artisan route:cache --quiet
RUN php artisan view:cache --quiet

# Set permissions
RUN chown -R www-data:www-data /var/www/html
RUN chmod -R 755 storage
RUN chmod -R 755 bootstrap/cache
RUN find storage -type d -exec chmod 755 {} \;
RUN find bootstrap/cache -type d -exec chmod 755 {} \;

# Enable Apache mod_rewrite
RUN a2enmod rewrite

# Configure Apache
COPY ./docker/apache.conf /etc/apache2/sites-available/000-default.conf

# Set ServerName to suppress Apache warning
RUN echo "ServerName localhost" >> /etc/apache2/apache2.conf

# Expose port
EXPOSE 80

# Start Apache
CMD ["apache2-foreground"]
