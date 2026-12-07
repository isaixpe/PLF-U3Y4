# Alerta Fresca: supermercado

Necesitas Python 3, SWI-Prolog disponible como `swipl` y un navegador moderno.

1. Abre una terminal en esta carpeta.
2. Ejecuta `python3 server.py` en Linux o macOS, o `py server.py` en Windows.
3. Abre en tu navegador la dirección que aparece en la terminal. Déjala abierta mientras uses la aplicación.
4. Para detener el programa, vuelve a la terminal y pulsa Ctrl+C.

Pulsa «Agregar ejemplos» para probar el inventario y selecciona un lote en «Tu producto, de cerca» para ver su imagen. Si no hay una imagen individual para ese producto, se muestra un aviso. Las fotografías y sus créditos están en `images/`. La aplicación funciona sin conexión a internet una vez instalados sus requisitos.

El inventario se guarda localmente en `inventario.pldata`. Esta copia del proyecto empieza sin inventario. Si tienes uno anterior y deseas conservarlo, cierra el servidor y copia ese archivo a esta carpeta; si aquí ya existe uno, respáldalo antes de reemplazarlo. No uses dos instancias simultáneamente en la misma carpeta.
