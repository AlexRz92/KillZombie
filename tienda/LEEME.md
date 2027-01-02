# Publicar KillZone en Google Play

Ya está listo en esta carpeta: la ficha (`ficha.md`), la política de privacidad (`privacidad.md`) y las imágenes (`imagenes/`).

## Lo que tienes que hacer tú
1. **Cuenta de desarrollador** en play.google.com/console. Google cobra un pago único y pide verificar tu identidad.
2. **Poner la política de privacidad en una página pública** con tu correo y pegar el enlace en la consola.
3. **Crear tu firma** (una sola vez, en una computadora con Java) y guardar el archivo y la clave en un sitio seguro:

   ```
   keytool -genkeypair -v -keystore killzone.keystore -alias killzone -keyalg RSA -keysize 2048 -validity 10000
   base64 -w0 killzone.keystore > killzone.txt
   ```

   La clave de la llave y la del almacén tienen que ser la misma.
4. **Guardarla en GitHub** → Settings → Secrets and variables → Actions → New repository secret:
   - `KEYSTORE_BASE64`: el contenido de `killzone.txt`
   - `KEYSTORE_PASSWORD`: la clave
   - `KEYSTORE_ALIAS`: `killzone`

   Nunca subas el archivo `.keystore` al repositorio ni se lo mandes a nadie, tampoco por un chat.
5. En **Actions → Paquete para Google Play**, vuelve a lanzar la última ejecución. Sale `KillZone-tienda`, que es el `.aab` que se sube.
6. **Prueba cerrada**: las cuentas personales nuevas necesitan 12 personas apuntadas durante 14 días seguidos antes de poder publicar para todos.

## Ten en cuenta
- Sin la firma, el paquete sale como `PRUEBA-no-publicar`: sirve para ver que se construye, no para subirlo.
- El identificador `com.alexrz92.killzombie` **no se puede cambiar después de publicar**. Si quieres otro, hay que decidirlo antes.
- El APK de pruebas y la versión de la tienda llevan firmas distintas: para pasar de uno a otro hay que desinstalar. Antes, usa **Ajustes → Pasar partida** para no perder nada.
- La versión de la tienda se construye con Godot 4.7; el APK de pruebas, con 4.3. Hay que probarla en un teléfono antes de publicarla.
- Cada subida a la tienda necesita un número mayor en `version/code`.
