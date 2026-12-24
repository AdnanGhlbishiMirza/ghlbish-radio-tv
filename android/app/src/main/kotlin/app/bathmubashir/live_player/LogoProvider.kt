package app.bathmubashir.live_player

import android.content.ContentProvider
import android.content.ContentValues
import android.net.Uri
import android.os.ParcelFileDescriptor
import java.io.File
import java.io.FileNotFoundException

/** Lets the car screen and the media notification read the station logos that ship with the app, and nothing else. */
class LogoProvider : ContentProvider() {
    override fun onCreate() = true

    override fun getType(uri: Uri) = "image/webp"

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        val name = uri.lastPathSegment.orEmpty()
        if (mode != "r" || !Regex("[0-9a-f]+\\.webp").matches(name)) throw FileNotFoundException("$uri")
        val folder = File(context!!.cacheDir, "logos").apply { mkdirs() }
        val file = File(folder, name)
        if (!file.exists()) {
            // Written aside first: several pictures are asked for at once.
            val part = File.createTempFile(name, null, folder)
            context!!.assets.open("flutter_assets/assets/logos/$name").use { from ->
                part.outputStream().use { from.copyTo(it) }
            }
            part.renameTo(file)
        }
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    override fun query(uri: Uri, projection: Array<String>?, selection: String?, args: Array<String>?, sort: String?) = null
    override fun insert(uri: Uri, values: ContentValues?) = null
    override fun update(uri: Uri, values: ContentValues?, selection: String?, args: Array<String>?) = 0
    override fun delete(uri: Uri, selection: String?, args: Array<String>?) = 0
}
