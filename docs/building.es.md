# Construcción de backSweep

[Read it in English](building.md)

backSweep es un paquete de Swift sin dependencias externas. Se construye con las herramientas de Swift de Xcode 16 o posterior, en un Mac. Todos los comandos se ejecutan desde la raíz del repositorio.

## Aplicación

La aplicación se construye mediante el siguiente comando.

`scripts/build-app.sh`

Este comando genera `build/backSweep.app`, para Apple silicon e Intel, con una firma ad hoc. Se le puede agregar un número de versión como parámetro, por ejemplo `scripts/build-app.sh 1.2.0`. Sin él, la versión es `0.0.0`.

## Pruebas

Las pruebas de la lógica se ejecutan mediante:

`swift test`

Cubren la búsqueda de `mo`, los argumentos de cada comando, la lectura de lo que escribe Mole y el terminal. Ninguna ejecuta el Mole instalado.

El formato del código y las traducciones se comprueban mediante:

`swift format lint --recursive --strict Sources Tests Package.swift`

`python3 scripts/check-translations.py`

También hay una prueba de la interfaz, `scripts/ui-test.sh`, que abre la app, pulsa sus botones y hace capturas. Sustituye `mo` por un doble que no borra nada, así que solo se ejecuta en GitHub Actions.

Durante el desarrollo solo se deben ejecutar los comandos con `--dry-run`, porque `mo clean` borra archivos sin preguntar.

## Módulos

* `BackSweepCore`: lógica sin interfaz. Busca `mo`, lo ejecuta y entiende lo que escribe. Las pruebas cubren este módulo.
* `BackSweep`: el menú, la burbuja y las vistas, en SwiftUI.

## Publicación de una versión

Las versiones las publica GitHub Actions. Al fusionar un pull request en `main`, el workflow `Release` calcula la versión por el tipo que lleva su título: `feat` sube el segundo número, `fix` el tercero y `!` tras el tipo, el primero. El resto de tipos no publica nada.

Después ejecuta las pruebas, construye la app con esa versión y crea la etiqueta, la lista de cambios y una versión preliminar con el archivo `.zip`. La versión solo se guarda en la etiqueta. Tras probarla, el responsable del proyecto convierte la versión preliminar en definitiva.
