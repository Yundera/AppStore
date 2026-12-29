# NetBox configuration for the Yundera listing.
#
# Seeded once (create-if-absent) in place of LinuxServer's template, which ships
# LOGIN_REQUIRED = False. Every deployment value is read from the container's
# environment, which the compose sets from the app's generated secrets and the
# addresses Maison serves the app at, so nothing here needs editing.
# Any NetBox setting can be added below:
# https://netboxlabs.com/docs/netbox/configuration/
import os


def _list(name):
    return [v.strip() for v in os.environ.get(name, '').split(',') if v.strip()]


# Every address the app is served at, plus localhost for the container's health check.
ALLOWED_HOSTS = _list('NETBOX_ALLOWED_HOSTS') + ['localhost', '127.0.0.1']
CSRF_TRUSTED_ORIGINS = _list('NETBOX_CSRF_TRUSTED_ORIGINS')

DATABASES = {
    'default': {
        'NAME': os.environ.get('DB_NAME', 'netbox'),
        'USER': os.environ.get('DB_USER', 'netbox'),
        'PASSWORD': os.environ.get('DB_PASSWORD', ''),
        'HOST': os.environ.get('DB_HOST', 'netbox-db'),
        'PORT': os.environ.get('DB_PORT', ''),
        'CONN_MAX_AGE': 300,
    },
}

REDIS = {
    'tasks': {
        'HOST': os.environ.get('REDIS_HOST', 'netbox-valkey'),
        'PORT': int(os.environ.get('REDIS_PORT', '6379')),
        'USERNAME': '',
        'PASSWORD': '',
        'DATABASE': 0,
        'SSL': False,
    },
    'caching': {
        'HOST': os.environ.get('REDIS_HOST', 'netbox-valkey'),
        'PORT': int(os.environ.get('REDIS_PORT', '6379')),
        'USERNAME': '',
        'PASSWORD': '',
        'DATABASE': 1,
        'SSL': False,
    },
}

SECRET_KEY = os.environ['NETBOX_SECRET_KEY']

# Nothing is readable without signing in.
LOGIN_REQUIRED = True

TIME_ZONE = os.environ.get('TZ') or 'UTC'

# Custom scripts live in the app folder with the rest of the state
# (uploaded images and attachments are in /config/media).
SCRIPTS_ROOT = '/config/scripts'
