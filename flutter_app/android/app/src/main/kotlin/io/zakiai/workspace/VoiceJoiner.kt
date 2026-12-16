package io.zakiai.workspace

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.nio.ByteBuffer

/**
 * Joins the pieces of one voice take (the recording is stopped each time the person pauses it, so the part so far can be heard and its words written) into ONE
 * file, in order, WITHOUT re-encoding: the samples of each piece are copied into a new MP4 with their times moved on by the length of what came before.
 * Called from `lib/src/chat/platform_real.dart` (`SystemAudioJoiner`).
 */
object VoiceJoiner {
    const val CHANNEL = "io.zakiai.workspace/voice"

    // one AAC frame (1024 samples at 44.1 kHz), the gap kept between two pieces
    private const val FRAME_US = 23_220L

    fun join(paths: List<String>, out: String): Boolean {
        var muxer: MediaMuxer? = null
        var started = false
        try {
            muxer = MediaMuxer(out, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            var track = -1
            var offsetUs = 0L
            val buffer = ByteBuffer.allocate(256 * 1024)
            val info = MediaCodec.BufferInfo()
            for (path in paths) {
                val extractor = MediaExtractor()
                try {
                    extractor.setDataSource(path)
                    var audio = -1
                    for (i in 0 until extractor.trackCount) {
                        val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: ""
                        if (mime.startsWith("audio/")) {
                            audio = i
                            break
                        }
                    }
                    if (audio < 0) return false
                    extractor.selectTrack(audio)
                    if (track < 0) {
                        track = muxer.addTrack(extractor.getTrackFormat(audio))
                        muxer.start()
                        started = true
                    }
                    var lastUs = 0L
                    while (true) {
                        buffer.clear()
                        val size = extractor.readSampleData(buffer, 0)
                        if (size < 0) break
                        val flags = if ((extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0
                        info.set(0, size, extractor.sampleTime + offsetUs, flags)
                        muxer.writeSampleData(track, buffer, info)
                        if (extractor.sampleTime > lastUs) lastUs = extractor.sampleTime
                        extractor.advance()
                    }
                    offsetUs += lastUs + FRAME_US
                } finally {
                    extractor.release()
                }
            }
            if (started) muxer.stop()
            return started
        } catch (e: Exception) {
            return false
        } finally {
            try {
                muxer?.release()
            } catch (e: Exception) {
                // nothing to release
            }
        }
    }
}
