import os
import yaml
from jinja2 import Template

TEMPLATE_PATH = '/app/haproxy.cfg.j2'
CONFIG_PATH = '/app/config.yaml'
OUTPUT_CFG = '/etc/haproxy/haproxy.cfg'
SOCKET_DIR = '/run/haproxy'

def main():
    # Создаём директорию для сокета
    os.makedirs(SOCKET_DIR, exist_ok=True)
    os.chmod(SOCKET_DIR, 0o755)

    # Читаем конфиг
    with open(CONFIG_PATH) as f:
        config = yaml.safe_load(f)

    # Рендерим шаблон
    with open(TEMPLATE_PATH) as f:
        template = Template(f.read())

    rendered = template.render(clusters=config['clusters'])

    # Пишем конфиг с гарантированным завершающим \n
    os.makedirs(os.path.dirname(OUTPUT_CFG), exist_ok=True)
    with open(OUTPUT_CFG, 'w') as f:
        f.write(rendered.rstrip('\n') + '\n')  # гарантируем один \n в конце

    # Запускаем HAProxy
    os.execv('/usr/sbin/haproxy', ['/usr/sbin/haproxy', '-f', OUTPUT_CFG, '-W', '-db'])

if __name__ == '__main__':
    main()