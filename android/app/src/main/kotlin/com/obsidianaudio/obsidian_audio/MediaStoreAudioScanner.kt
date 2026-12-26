package com.obsidianaudio.obsidian_audio

import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.media.RingtoneManager
import android.media.audiofx.AudioEffect
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import android.util.Size
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/**
 * Native MediaStore scanner, album-art thumbnail extractor/cache, file metadata
 * reader, sidecar lyrics finder, and Android system integration helpers.
 *
 * All heavy I/O runs on a single background executor so the Flutter UI thread
 * stays completely smooth even on libraries with thousands of tracks.
 */
class MediaStoreAudioScanner(
    private val context: Context,
    private val activityProvider: () -> android.app.Activity?
) : MethodChannel.MethodCallHandler {

    private val executor = Executors.newSingleThreadExecutor()
    private val artworkCacheDir: File by lazy {
        File(context.cacheDir, "artwork_cache").apply {
            if (!exists()) mkdirs()
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scanAudioFiles" -> {
                val minDurationMs = (call.argument<Number>("minDurationMs")?.toLong()) ?: 0L
                val minSizeBytes = (call.argument<Number>("minSizeBytes")?.toLong()) ?: 0L
                val excludedFolders = call.argument<List<String>>("excludedFolders") ?: emptyList()
                val extractArtwork = call.argument<Boolean>("extractArtwork") ?: true
                executor.execute {
                    try {
                        val tracks = queryAudioTracks(
                            minDurationMs = minDurationMs,
                            minSizeBytes = minSizeBytes,
                            excludedFolders = excludedFolders,
                            extractArtwork = extractArtwork
                        )
                        postSuccess(result, tracks)
                    } catch (e: Exception) {
                        postError(result, "SCAN_FAILED", e.message ?: "Failed to scan local audio.", null)
                    }
                }
            }

            "extractArtwork" -> {
                val trackId = call.argument<Number>("trackId")?.toLong()
                val albumId = call.argument<Number>("albumId")?.toLong()
                val filePath = call.argument<String>("filePath")
                val sizePx = call.argument<Int>("size") ?: 512
                if (trackId == null) {
                    result.error("INVALID_ARGS", "trackId is required", null)
                    return
                }
                executor.execute {
                    try {
                        val cachedPath = getOrCreateArtwork(trackId, albumId, filePath, sizePx)
                        postSuccess(result, cachedPath)
                    } catch (e: Exception) {
                        postSuccess(result, null)
                    }
                }
            }

            "getTrackDetails" -> {
                val filePath = call.argument<String>("filePath")
                val contentUri = call.argument<String>("contentUri")
                executor.execute {
                    try {
                        val details = readDetailedMetadata(filePath, contentUri)
                        postSuccess(result, details)
                    } catch (e: Exception) {
                        postError(result, "METADATA_FAILED", e.message, null)
                    }
                }
            }

            "findSidecarLyrics" -> {
                val audioPath = call.argument<String>("audioPath")
                if (audioPath.isNullOrBlank()) {
                    result.success(null)
                    return
                }
                executor.execute {
                    try {
                        val found = locateSidecarLyrics(audioPath)
                        postSuccess(result, found)
                    } catch (e: Exception) {
                        postSuccess(result, null)
                    }
                }
            }

            "getArtworkCacheSize" -> {
                executor.execute {
                    postSuccess(result, directorySize(artworkCacheDir))
                }
            }

            "clearArtworkCache" -> {
                executor.execute {
                    var clearedBytes = 0L
                    artworkCacheDir.listFiles()?.forEach { f ->
                        if (f.isFile) {
                            clearedBytes += f.length()
                            f.delete()
                        }
                    }
                    postSuccess(result, clearedBytes)
                }
            }

            "getArtworkContentUri" -> {
                val filePath = call.argument<String>("filePath")
                if (filePath.isNullOrBlank()) {
                    result.success(null)
                    return
                }
                try {
                    val file = File(filePath)
                    if (!file.exists()) {
                        result.success(null)
                        return
                    }
                    val authority = "${context.packageName}.fileprovider"
                    val uri = androidx.core.content.FileProvider.getUriForFile(context, authority, file)
                    result.success(uri.toString())
                } catch (e: Exception) {
                    result.success(null)
                }
            }

            "deleteTrack" -> {
                val trackId = call.argument<Number>("trackId")?.toLong()
                val filePath = call.argument<String>("filePath")
                if (trackId == null) {
                    result.error("INVALID_ARGS", "trackId is required", null)
                    return
                }
                executor.execute {
                    try {
                        val deleted = deleteAudioTrack(trackId, filePath)
                        postSuccess(result, deleted)
                    } catch (e: Exception) {
                        postError(result, "DELETE_FAILED", e.message, null)
                    }
                }
            }

            "setAsRingtone" -> {
                val trackId = call.argument<Number>("trackId")?.toLong()
                if (trackId == null) {
                    result.error("INVALID_ARGS", "trackId is required", null)
                    return
                }
                if (!Settings.System.canWrite(context)) {
                    try {
                        val intent = Intent(Settings.ACTION_MANAGE_WRITE_SETTINGS).apply {
                            data = Uri.parse("package:${context.packageName}")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        context.startActivity(intent)
                    } catch (_: Exception) {}
                    result.success(mapOf("ok" to false, "needsPermission" to true))
                    return
                }
                try {
                    val uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, trackId)
                    RingtoneManager.setActualDefaultRingtoneUri(context, RingtoneManager.TYPE_RINGTONE, uri)
                    result.success(mapOf("ok" to true, "needsPermission" to false))
                } catch (e: Exception) {
                    result.error("RINGTONE_FAILED", e.message, null)
                }
            }

            "openSystemEqualizer" -> {
                val sessionId = call.argument<Int>("audioSessionId") ?: AudioEffect.ERROR_BAD_VALUE
                try {
                    val intent = Intent(AudioEffect.ACTION_DISPLAY_AUDIO_EFFECT_CONTROL_PANEL).apply {
                        if (sessionId > 0) {
                            putExtra(AudioEffect.EXTRA_AUDIO_SESSION, sessionId)
                        }
                        putExtra(AudioEffect.EXTRA_PACKAGE_NAME, context.packageName)
                        putExtra(AudioEffect.EXTRA_CONTENT_TYPE, AudioEffect.CONTENT_TYPE_MUSIC)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    if (intent.resolveActivity(context.packageManager) != null) {
                        context.startActivity(intent)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                } catch (e: Exception) {
                    result.success(false)
                }
            }

            "isIgnoringBatteryOptimizations" -> {
                val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                result.success(pm.isIgnoringBatteryOptimizations(context.packageName))
            }

            "requestIgnoreBatteryOptimizations" -> {
                try {
                    val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                    if (!pm.isIgnoringBatteryOptimizations(context.packageName)) {
                        val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                            data = Uri.parse("package:${context.packageName}")
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        context.startActivity(intent)
                    }
                    result.success(true)
                } catch (e: Exception) {
                    try {
                        val fallback = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        context.startActivity(fallback)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
            }

            "triggerMediaScan" -> {
                val paths = call.argument<List<String>>("paths") ?: emptyList()
                if (paths.isEmpty()) {
                    result.success(true)
                    return
                }
                try {
                    MediaScannerConnection.scanFile(
                        context,
                        paths.toTypedArray(),
                        null
                    ) { _, _ -> }
                    result.success(true)
                } catch (e: Exception) {
                    result.success(false)
                }
            }

            "getAndroidSdkVersion" -> {
                result.success(Build.VERSION.SDK_INT)
            }

            else -> result.notImplemented()
        }
    }

    private fun queryAudioTracks(
        minDurationMs: Long,
        minSizeBytes: Long,
        excludedFolders: List<String>,
        extractArtwork: Boolean
    ): List<Map<String, Any?>> {
        val resolver: ContentResolver = context.contentResolver
        val results = mutableListOf<Map<String, Any?>>()

        val normalizedExclusions = excludedFolders
            .map { it.trim().trimEnd('/').lowercase() }
            .filter { it.isNotEmpty() }

        val projectionList = mutableListOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.ARTIST_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.MIME_TYPE,
            MediaStore.Audio.Media.YEAR,
            MediaStore.Audio.Media.TRACK,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.DATE_MODIFIED,
            MediaStore.Audio.Media.COMPOSER,
            MediaStore.Audio.Media.DISPLAY_NAME
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            projectionList.add(MediaStore.Audio.Media.BITRATE)
            projectionList.add(MediaStore.Audio.Media.GENRE)
            projectionList.add(MediaStore.Audio.Media.DISC_NUMBER)
            projectionList.add(MediaStore.Audio.Media.ALBUM_ARTIST)
        }

        val genreMap = if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            loadLegacyGenreMap(resolver)
        } else {
            emptyMap()
        }

        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0"
        val sortOrder = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"

        resolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            projectionList.toTypedArray(),
            selection,
            null,
            sortOrder
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleIdx = cursor.getColumnIndex(MediaStore.Audio.Media.TITLE)
            val artistIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ARTIST)
            val albumIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM)
            val albumIdIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM_ID)
            val artistIdIdx = cursor.getColumnIndex(MediaStore.Audio.Media.ARTIST_ID)
            val durationIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DURATION)
            val sizeIdx = cursor.getColumnIndex(MediaStore.Audio.Media.SIZE)
            val dataIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
            val mimeIdx = cursor.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
            val yearIdx = cursor.getColumnIndex(MediaStore.Audio.Media.YEAR)
            val trackIdx = cursor.getColumnIndex(MediaStore.Audio.Media.TRACK)
            val dateAddedIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATE_ADDED)
            val dateModifiedIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATE_MODIFIED)
            val composerIdx = cursor.getColumnIndex(MediaStore.Audio.Media.COMPOSER)
            val displayNameIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DISPLAY_NAME)
            val bitrateIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.BITRATE)
            } else -1
            val genreIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.GENRE)
            } else -1
            val discIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.DISC_NUMBER)
            } else -1
            val albumArtistIdx = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                cursor.getColumnIndex(MediaStore.Audio.Media.ALBUM_ARTIST)
            } else -1

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idIdx)
                val durationMs = if (durationIdx >= 0) cursor.getLong(durationIdx) else 0L
                val sizeBytes = if (sizeIdx >= 0) cursor.getLong(sizeIdx) else 0L
                val filePath = if (dataIdx >= 0) cursor.getString(dataIdx) ?: "" else ""

                if (durationMs < minDurationMs) continue
                if (sizeBytes < minSizeBytes) continue

                val folderPath = if (filePath.isNotEmpty()) {
                    File(filePath).parent ?: ""
                } else ""

                val lowerFolder = folderPath.lowercase()
                if (normalizedExclusions.any { ex -> lowerFolder == ex || lowerFolder.startsWith("$ex/") }) {
                    continue
                }

                // Skip non-existent files if path is directly visible and missing
                if (filePath.isNotEmpty()) {
                    val f = File(filePath)
                    if (!f.exists() && sizeBytes == 0L) continue
                }

                val displayName = if (displayNameIdx >= 0) cursor.getString(displayNameIdx) ?: "" else ""
                val rawTitle = if (titleIdx >= 0) cursor.getString(titleIdx) else null
                val title = when {
                    !rawTitle.isNullOrBlank() -> rawTitle.trim()
                    displayName.isNotBlank() -> displayName.substringBeforeLast('.')
                    filePath.isNotBlank() -> File(filePath).nameWithoutExtension
                    else -> "Unknown Title"
                }

                val rawArtist = if (artistIdx >= 0) cursor.getString(artistIdx) else null
                val artist = if (rawArtist.isNullOrBlank() || rawArtist == "<unknown>") "Unknown Artist" else rawArtist.trim()

                val rawAlbum = if (albumIdx >= 0) cursor.getString(albumIdx) else null
                val album = if (rawAlbum.isNullOrBlank() || rawAlbum == "<unknown>") "Unknown Album" else rawAlbum.trim()

                val albumId = if (albumIdIdx >= 0) cursor.getLong(albumIdIdx) else 0L
                val artistId = if (artistIdIdx >= 0) cursor.getLong(artistIdIdx) else 0L
                val mimeType = if (mimeIdx >= 0) cursor.getString(mimeIdx) ?: "" else ""
                val year = if (yearIdx >= 0) cursor.getInt(yearIdx) else 0
                val rawTrackNum = if (trackIdx >= 0) cursor.getInt(trackIdx) else 0
                val discFromTrack = if (rawTrackNum >= 1000) rawTrackNum / 1000 else 1
                val trackNum = if (rawTrackNum >= 1000) rawTrackNum % 1000 else rawTrackNum
                val discNumber = if (discIdx >= 0 && !cursor.isNull(discIdx)) {
                    val d = cursor.getString(discIdx)
                    d?.substringBefore('/')?.toIntOrNull() ?: discFromTrack
                } else discFromTrack

                val dateAdded = if (dateAddedIdx >= 0) cursor.getLong(dateAddedIdx) else 0L
                val dateModified = if (dateModifiedIdx >= 0) cursor.getLong(dateModifiedIdx) else 0L
                val composer = if (composerIdx >= 0) cursor.getString(composerIdx) ?: "" else ""
                val bitrateBps = if (bitrateIdx >= 0 && !cursor.isNull(bitrateIdx)) cursor.getInt(bitrateIdx) else 0
                val rawGenre = if (genreIdx >= 0 && !cursor.isNull(genreIdx)) {
                    cursor.getString(genreIdx)
                } else {
                    genreMap[id]
                }
                val genre = if (rawGenre.isNullOrBlank()) "Unknown Genre" else rawGenre.trim()
                val rawAlbumArtist = if (albumArtistIdx >= 0 && !cursor.isNull(albumArtistIdx)) {
                    cursor.getString(albumArtistIdx)
                } else null
                val albumArtist = if (rawAlbumArtist.isNullOrBlank()) artist else rawAlbumArtist.trim()

                val contentUri = ContentUris.withAppendedId(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    id
                ).toString()

                val artworkPath = if (extractArtwork) {
                    val cached = File(artworkCacheDir, "alb_${albumId}_${id}.jpg")
                    val cachedByAlbum = if (albumId > 0) File(artworkCacheDir, "album_$albumId.jpg") else null
                    when {
                        cachedByAlbum != null && cachedByAlbum.exists() && cachedByAlbum.length() > 0 -> cachedByAlbum.absolutePath
                        cached.exists() && cached.length() > 0 -> cached.absolutePath
                        else -> null
                    }
                } else null

                results.add(
                    mapOf(
                        "id" to id,
                        "title" to title,
                        "artist" to artist,
                        "albumArtist" to albumArtist,
                        "album" to album,
                        "albumId" to albumId,
                        "artistId" to artistId,
                        "genre" to genre,
                        "durationMs" to durationMs,
                        "sizeBytes" to sizeBytes,
                        "filePath" to filePath,
                        "folderPath" to folderPath,
                        "contentUri" to contentUri,
                        "mimeType" to mimeType,
                        "year" to year,
                        "trackNumber" to trackNum,
                        "discNumber" to discNumber,
                        "dateAdded" to dateAdded,
                        "dateModified" to dateModified,
                        "composer" to composer,
                        "bitrateKbps" to if (bitrateBps > 0) bitrateBps / 1000 else 0,
                        "artworkPath" to artworkPath,
                        "displayName" to displayName
                    )
                )
            }
        }
        return results
    }

    private fun loadLegacyGenreMap(resolver: ContentResolver): Map<Long, String> {
        val map = mutableMapOf<Long, String>()
        try {
            val genresUri = MediaStore.Audio.Genres.EXTERNAL_CONTENT_URI
            resolver.query(
                genresUri,
                arrayOf(MediaStore.Audio.Genres._ID, MediaStore.Audio.Genres.NAME),
                null,
                null,
                null
            )?.use { cursor ->
                val idIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Genres._ID)
                val nameIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Genres.NAME)
                while (cursor.moveToNext()) {
                    val genreId = cursor.getLong(idIdx)
                    val genreName = cursor.getString(nameIdx) ?: continue
                    val membersUri = MediaStore.Audio.Genres.Members.getContentUri("external", genreId)
                    resolver.query(
                        membersUri,
                        arrayOf(MediaStore.Audio.Genres.Members.AUDIO_ID),
                        null,
                        null,
                        null
                    )?.use { mCursor ->
                        val aIdx = mCursor.getColumnIndexOrThrow(MediaStore.Audio.Genres.Members.AUDIO_ID)
                        while (mCursor.moveToNext()) {
                            val audioId = mCursor.getLong(aIdx)
                            if (!map.containsKey(audioId)) {
                                map[audioId] = genreName
                            }
                        }
                    }
                }
            }
        } catch (_: Exception) {
        }
        return map
    }

    private fun getOrCreateArtwork(
        trackId: Long,
        albumId: Long?,
        filePath: String?,
        sizePx: Int
    ): String? {
        val safeAlbumId = albumId ?: 0L
        val albumFile = if (safeAlbumId > 0) File(artworkCacheDir, "album_$safeAlbumId.jpg") else null
        if (albumFile != null && albumFile.exists() && albumFile.length() > 0) {
            return albumFile.absolutePath
        }
        val trackFile = File(artworkCacheDir, "track_$trackId.jpg")
        if (trackFile.exists() && trackFile.length() > 0) {
            return trackFile.absolutePath
        }
        val noArtMarker = if (safeAlbumId > 0) {
            File(artworkCacheDir, ".noart_alb_$safeAlbumId")
        } else {
            File(artworkCacheDir, ".noart_trk_$trackId")
        }
        if (noArtMarker.exists()) return null

        var bitmap: Bitmap? = null

        // 1. Try embedded picture from MediaMetadataRetriever (highest quality, works across Android versions)
        if (!filePath.isNullOrBlank()) {
            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(filePath)
                val artBytes = retriever.embeddedPicture
                if (artBytes != null && artBytes.isNotEmpty()) {
                    bitmap = decodeScaledBitmap(artBytes, sizePx)
                }
            } catch (_: Exception) {
            } finally {
                try { retriever.release() } catch (_: Exception) {}
            }
        }

        // 2. Fallback: ContentResolver.loadThumbnail on API 29+
        if (bitmap == null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            try {
                val trackUri = ContentUris.withAppendedId(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
                    trackId
                )
                bitmap = context.contentResolver.loadThumbnail(trackUri, Size(sizePx, sizePx), null)
            } catch (_: Exception) {
            }
        }

        // 3. Fallback: folder cover image (cover.jpg / folder.jpg / album.jpg)
        if (bitmap == null && !filePath.isNullOrBlank()) {
            val parent = File(filePath).parentFile
            if (parent != null && parent.isDirectory) {
                val candidates = listOf(
                    "cover.jpg", "cover.png", "folder.jpg", "folder.png",
                    "album.jpg", "album.png", "front.jpg", "front.png",
                    "Cover.jpg", "Folder.jpg"
                )
                for (name in candidates) {
                    val f = File(parent, name)
                    if (f.exists() && f.isFile && f.length() in 1..8_000_000) {
                        bitmap = decodeScaledBitmapFile(f.absolutePath, sizePx)
                        if (bitmap != null) break
                    }
                }
            }
        }

        // 4. Fallback: MediaStore album art URI
        if (bitmap == null && safeAlbumId > 0) {
            try {
                val sArtworkUri = Uri.parse("content://media/external/audio/albumart")
                val albumArtUri = ContentUris.withAppendedId(sArtworkUri, safeAlbumId)
                context.contentResolver.openInputStream(albumArtUri)?.use { stream ->
                    val bytes = stream.readBytes()
                    if (bytes.isNotEmpty()) {
                        bitmap = decodeScaledBitmap(bytes, sizePx)
                    }
                }
            } catch (_: Exception) {
            }
        }

        if (bitmap == null) {
            try { noArtMarker.createNewFile() } catch (_: Exception) {}
            return null
        }

        val target = albumFile ?: trackFile
        return try {
            FileOutputStream(target).use { out ->
                bitmap!!.compress(Bitmap.CompressFormat.JPEG, 88, out)
            }
            bitmap?.recycle()
            target.absolutePath
        } catch (e: Exception) {
            bitmap?.recycle()
            null
        }
    }

    private fun decodeScaledBitmap(bytes: ByteArray, maxSize: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        var sampleSize = 1
        while (bounds.outWidth / sampleSize > maxSize * 1.5 || bounds.outHeight / sampleSize > maxSize * 1.5) {
            sampleSize *= 2
        }
        val opts = BitmapFactory.Options().apply {
            inSampleSize = sampleSize
            inPreferredConfig = Bitmap.Config.RGB_565
        }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
    }

    private fun decodeScaledBitmapFile(path: String, maxSize: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        var sampleSize = 1
        while (bounds.outWidth / sampleSize > maxSize * 1.5 || bounds.outHeight / sampleSize > maxSize * 1.5) {
            sampleSize *= 2
        }
        val opts = BitmapFactory.Options().apply {
            inSampleSize = sampleSize
            inPreferredConfig = Bitmap.Config.RGB_565
        }
        return BitmapFactory.decodeFile(path, opts)
    }

    private fun readDetailedMetadata(filePath: String?, contentUri: String?): Map<String, Any?> {
        val retriever = MediaMetadataRetriever()
        val info = mutableMapOf<String, Any?>()
        try {
            if (!filePath.isNullOrBlank() && File(filePath).canRead()) {
                retriever.setDataSource(filePath)
            } else if (!contentUri.isNullOrBlank()) {
                retriever.setDataSource(context, Uri.parse(contentUri))
            } else {
                return info
            }
            val bitrate = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_BITRATE)?.toIntOrNull()
            val sampleRate = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_SAMPLERATE)?.toIntOrNull()
            } else null
            val bitsPerSample = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_BITS_PER_SAMPLE)?.toIntOrNull()
            } else null
            val mimeType = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_MIMETYPE)
            val composer = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_COMPOSER)
            val genre = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_GENRE)
            val year = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_YEAR)
            val disc = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DISC_NUMBER)
            val albumArtist = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ALBUMARTIST)
            val durationMs = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull()

            info["bitrateKbps"] = if (bitrate != null && bitrate > 0) bitrate / 1000 else null
            info["sampleRateHz"] = sampleRate
            info["bitsPerSample"] = bitsPerSample
            info["mimeType"] = mimeType
            info["composer"] = composer
            info["genre"] = genre
            info["year"] = year?.toIntOrNull()
            info["discNumber"] = disc?.substringBefore('/')?.toIntOrNull()
            info["albumArtist"] = albumArtist
            info["durationMs"] = durationMs
        } catch (_: Exception) {
        } finally {
            try { retriever.release() } catch (_: Exception) {}
        }
        return info
    }

    private fun locateSidecarLyrics(audioPath: String): Map<String, String>? {
        val audioFile = File(audioPath)
        val parent = audioFile.parentFile ?: return null
        val baseName = audioFile.nameWithoutExtension

        val candidates = listOf(
            File(parent, "$baseName.lrc") to "lrc",
            File(parent, "$baseName.LRC") to "lrc",
            File(File(parent, "Lyrics"), "$baseName.lrc") to "lrc",
            File(File(parent, "lyrics"), "$baseName.lrc") to "lrc",
            File(parent, "$baseName.txt") to "txt",
            File(File(parent, "Lyrics"), "$baseName.txt") to "txt",
            File(File(parent, "lyrics"), "$baseName.txt") to "txt"
        )

        for ((file, ext) in candidates) {
            if (file.exists() && file.isFile && file.canRead() && file.length() in 1..500_000) {
                return try {
                    val content = file.readText(Charsets.UTF_8)
                    mapOf(
                        "content" to content,
                        "path" to file.absolutePath,
                        "type" to ext
                    )
                } catch (_: Exception) {
                    null
                }
            }
        }
        return null
    }

    private fun deleteAudioTrack(trackId: Long, filePath: String?): Map<String, Any?> {
        val uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, trackId)
        return try {
            val rows = context.contentResolver.delete(uri, null, null)
            if (rows > 0) {
                if (!filePath.isNullOrBlank()) {
                    try { File(filePath).delete() } catch (_: Exception) {}
                }
                mapOf("deleted" to true, "pendingIntent" to false)
            } else {
                mapOf("deleted" to false, "reason" to "No rows deleted")
            }
        } catch (e: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val act = activityProvider()
                if (act != null) {
                    val pendingIntent = MediaStore.createDeleteRequest(context.contentResolver, listOf(uri))
                    act.startIntentSenderForResult(pendingIntent.intentSender, 9042, null, 0, 0, 0)
                    return mapOf("deleted" to false, "pendingIntent" to true)
                }
            }
            mapOf("deleted" to false, "reason" to (e.message ?: "Permission denied"))
        }
    }

    private fun directorySize(dir: File): Long {
        var total = 0L
        dir.listFiles()?.forEach { file ->
            total += if (file.isDirectory) directorySize(file) else file.length()
        }
        return total
    }

    private fun postSuccess(result: MethodChannel.Result, value: Any?) {
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            result.success(value)
        }
    }

    private fun postError(result: MethodChannel.Result, code: String, message: String?, details: Any?) {
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            result.error(code, message, details)
        }
    }

    fun dispose() {
        executor.shutdown()
    }
}
