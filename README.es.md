<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark) and (prefers-reduced-motion: reduce)" srcset=".github/assets/banner-dark-static.svg">
    <source media="(prefers-reduced-motion: reduce)" srcset=".github/assets/banner-light-static.svg">
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/banner-dark.svg">
    <img src=".github/assets/banner-light.svg" alt="backSweep: una escoba barre bajo el nombre de la app" width="720">
  </picture>
</p>

# backSweep

[Read it in English](README.md)

backSweep es una app para la barra de menús de macOS que ejecuta [Mole](https://github.com/tw93/mole) con un clic.

[![CI](https://github.com/dsancalm/backSweep/actions/workflows/ci.yml/badge.svg)](https://github.com/dsancalm/backSweep/actions/workflows/ci.yml)
[![Licencia](https://img.shields.io/github/license/dsancalm/backSweep?label=licencia)](LICENSE)

backSweep es un proyecto independiente. No es una app oficial de Mole ni tiene relación con sus autores. Mole es una herramienta de línea de comandos de [tw93](https://github.com/tw93) que limpia y mantiene el Mac, y backSweep llama a la copia que ya está instalada.

## Funciones

Mole se usa desde el terminal. backSweep es para quien quiere el mismo resultado desde la barra de menús, sin escribir comandos.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/preview-es-dark.png">
    <img src=".github/assets/preview-es-light.png" alt="Vista previa de limpieza: gráfico de anillo con el espacio que se puede limpiar en cada categoría" width="420">
  </picture>
</p>

* **Vista previa de limpieza** y **Vista previa de optimización**: ejecutan `mo clean --dry-run` y `mo optimize --dry-run` en segundo plano. No cambian nada. El menú y el icono indican si están en marcha, han terminado o han fallado.
* **Gráfico de lo que se puede limpiar**: en anillo o en barras, agrupado por categoría o por carpeta, y con un tamaño mínimo para dejar fuera las partes pequeñas.
* **Limpiar** y **Optimizar**: ejecutan `mo clean` y `mo optimize` en una burbuja bajo el icono. Todo el proceso está a la vista, la contraseña se escribe allí y al terminar hay un botón para salir.
* **Siempre con confirmación**: `mo clean` borra sin preguntar, así que backSweep pregunta antes de empezar. Nunca se ejecuta en segundo plano.
* **Sin guardar la contraseña**: lo que se escribe va directo a macOS.
* **Inglés y castellano**, modo claro y oscuro.

## Requisitos

* macOS 13 o posterior, en un Mac con Apple silicon (M1 o posterior). No funciona en Intel. Las pruebas automáticas se ejecutan en macOS 15 y 26.
* Mole, instalado con [Homebrew](https://brew.sh). Si backSweep no lo encuentra, ofrece este comando para copiarlo:

```sh
brew install mole
```

backSweep busca `mo` en `/opt/homebrew/bin`, donde lo deja Homebrew, y en `/usr/local/bin`, la carpeta del instalador propio de Mole.

## Instalación

1. Descargue el archivo `.zip` de la última versión desde [Releases](https://github.com/dsancalm/backSweep/releases) y ábralo.
2. Mueva `backSweep.app` a la carpeta Aplicaciones y ábrala. macOS muestra un aviso, porque la app no está certificada ante notario por Apple.
3. Abra Ajustes del Sistema, entre en Privacidad y seguridad, baje hasta el final y pulse **Abrir igualmente**. Apple describe este paso en [Abrir apps de forma segura en el Mac](https://support.apple.com/es-es/102445).

La escoba aparece entonces en la barra de menús. No hay icono en el Dock.

Mole solo puede leer algunas carpetas, como la Papelera, si la app que lo ejecuta tiene Acceso total al disco. Mientras Mole trabaja, macOS también puede preguntar si backSweep puede controlar el Finder o System Events, porque Mole los consulta. Para incluir las carpetas protegidas, añada backSweep en Ajustes del Sistema, Privacidad y seguridad, Acceso total al disco.

## Uso

Para una primera limpieza, los pasos habituales son:

1. Pulse la escoba y elija **Vista previa de limpieza**.
2. Compruebe en el gráfico cuánto se puede limpiar y dónde. **Salida completa** muestra cada línea que ha escrito Mole.
3. Pulse **Limpiar…** y después **Limpiar ahora**. A partir de aquí Mole borra archivos y también vacía la Papelera.
4. Si Mole pregunta por las cachés del sistema, elija **Seguir con contraseña** u **Omitir cachés del sistema**.
5. Cuando termine, pulse **Salir**.

Para proteger una caché o la Papelera, ejecute `mo clean --whitelist` en el terminal. backSweep respeta esa lista, porque es Mole quien la lee.

## Documentación

La [documentación](docs/README.es.md) explica cómo funciona la app por dentro y cómo compilarla.

## Ayuda

Los problemas y las ideas van a las [issues](https://github.com/dsancalm/backSweep/issues). Si el problema está en lo que Mole borra o mide, es mejor comunicarlo a [Mole](https://github.com/tw93/mole/issues).

## Contribuir

Se aceptan contribuciones. Los pasos están en [CONTRIBUTING.md](.github/CONTRIBUTING.md).

## Licencia

backSweep es software libre con licencia [GPL-3.0](LICENSE). El material de otros autores se indica en [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). «Mole» es una marca del proyecto Mole.
