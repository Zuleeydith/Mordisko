# Imagen base de PHP 8.3
FROM php:8.3-cli

# Instalar herramientas y dependencias necesarias
RUN apt-get update && apt-get install -y \
    git unzip libpq-dev libzip-dev libonig-dev libxml2-dev libicu-dev \
    && docker-php-ext-install \
    pdo_pgsql pgsql mbstring bcmath zip xml intl \
    && rm -rf /var/lib/apt/lists/*

# Copiar Composer desde su imagen oficial
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

# Directorio de trabajo dentro del contenedor
WORKDIR /var/www/html

# Puerto que utilizará Laravel
EXPOSE 8000

# Iniciar el servidor de Laravel
CMD ["php", "artisan", "serve", "--host=0.0.0.0", "--port=8000"]