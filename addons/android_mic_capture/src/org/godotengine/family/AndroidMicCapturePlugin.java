package org.godotengine.family;

import android.Manifest;
import android.content.Context;
import android.content.pm.PackageManager;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.media.audiofx.AcousticEchoCanceler;
import android.os.Process;
import android.util.Log;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.ArrayList;
import java.util.List;

/**
 * Thread-safe Android AudioRecord capture plugin for Family.
 * Completely bypasses Godot 4.7.2's AudioDriverOpenSL unlocked input_buffer
 * (godotengine/godot#125545 SIGTRAP crash) while feeding PCM16 frames directly
 * into TwoVoIP's Opus/RNNoise/AGC encoder.
 */
public class AndroidMicCapturePlugin extends GodotPlugin {
    private static final String TAG = "AndroidMicCapture";
    private static final int DEFAULT_SAMPLE_RATE = 48000;

    private final Object ringLock = new Object();
    private short[] ringBuffer = new short[0];
    private int ringReadPos = 0;
    private int ringWritePos = 0;
    private int ringCount = 0;

    private volatile boolean running = false;
    private volatile int activeSampleRate = DEFAULT_SAMPLE_RATE;
    private boolean resumeAfterPause = false;
    private int lastPreferredRate = DEFAULT_SAMPLE_RATE;

    private AudioRecord audioRecord = null;
    private AcousticEchoCanceler echoCanceler = null;
    private Thread readerThread = null;

    public AndroidMicCapturePlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "AndroidMicCapture";
    }

    @UsedByGodot
    public boolean startCapture(int preferredRate) {
        synchronized (this) {
            if (running && audioRecord != null) {
                return true;
            }
            Context ctx = getContext();
            if (ctx == null) {
                Log.w(TAG, "startCapture failed: Context is null");
                return false;
            }
            if (ctx.checkSelfPermission(Manifest.permission.RECORD_AUDIO)
                    != PackageManager.PERMISSION_GRANTED) {
                Log.w(TAG, "startCapture failed: RECORD_AUDIO permission not granted");
                return false;
            }

            lastPreferredRate = preferredRate > 0 ? preferredRate : DEFAULT_SAMPLE_RATE;
            resumeAfterPause = false;

            List<Integer> candidateRates = new ArrayList<>();
            int[] rawRates = { lastPreferredRate, 48000, 44100, 16000 };
            for (int r : rawRates) {
                if (r > 0 && !candidateRates.contains(r)) {
                    candidateRates.add(r);
                }
            }

            int[] sources = {
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                MediaRecorder.AudioSource.MIC
            };

            AudioRecord chosenRecord = null;
            int chosenRate = 0;
            int chosenSource = -1;

            for (int source : sources) {
                for (int rate : candidateRates) {
                    int minBuf = AudioRecord.getMinBufferSize(
                            rate,
                            AudioFormat.CHANNEL_IN_MONO,
                            AudioFormat.ENCODING_PCM_16BIT);
                    if (minBuf <= 0) {
                        continue;
                    }
                    int bufBytes = Math.max(minBuf * 2, (rate / 5) * 2);
                    AudioRecord candidate = null;
                    try {
                        candidate = new AudioRecord(
                                source,
                                rate,
                                AudioFormat.CHANNEL_IN_MONO,
                                AudioFormat.ENCODING_PCM_16BIT,
                                bufBytes);
                        if (candidate.getState() != AudioRecord.STATE_INITIALIZED) {
                            candidate.release();
                            continue;
                        }
                        candidate.startRecording();
                        if (candidate.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) {
                            candidate.stop();
                            candidate.release();
                            continue;
                        }
                        chosenRecord = candidate;
                        chosenRate = rate;
                        chosenSource = source;
                        break;
                    } catch (SecurityException se) {
                        Log.w(TAG, "SecurityException creating AudioRecord: " + se.getMessage());
                        if (candidate != null) {
                            try { candidate.release(); } catch (Throwable ignored) {}
                        }
                        return false;
                    } catch (Throwable t) {
                        Log.w(TAG, "Failed AudioRecord src=" + source + " rate=" + rate + ": " + t.getMessage());
                        if (candidate != null) {
                            try { candidate.release(); } catch (Throwable ignored) {}
                        }
                    }
                }
                if (chosenRecord != null) {
                    break;
                }
            }

            if (chosenRecord == null) {
                Log.e(TAG, "Unable to initialize AudioRecord for any candidate source/rate");
                return false;
            }

            AcousticEchoCanceler aec = null;
            try {
                if (AcousticEchoCanceler.isAvailable()) {
                    aec = AcousticEchoCanceler.create(chosenRecord.getAudioSessionId());
                    if (aec != null) {
                        aec.setEnabled(true);
                    }
                }
            } catch (Throwable t) {
                Log.w(TAG, "AcousticEchoCanceler unavailable: " + t.getMessage());
                if (aec != null) {
                    try { aec.release(); } catch (Throwable ignored) {}
                    aec = null;
                }
            }

            synchronized (ringLock) {
                ringBuffer = new short[chosenRate];
                ringReadPos = 0;
                ringWritePos = 0;
                ringCount = 0;
            }

            audioRecord = chosenRecord;
            echoCanceler = aec;
            activeSampleRate = chosenRate;
            running = true;

            final AudioRecord recordRef = chosenRecord;
            final int readChunkSize = Math.max(256, chosenRate / 50);
            readerThread = new Thread(() -> runReaderLoop(recordRef, readChunkSize), "AndroidMicCapture");
            readerThread.setDaemon(true);
            readerThread.start();

            Log.i(TAG, "Started AudioRecord capture src=" + chosenSource
                    + " rate=" + chosenRate
                    + " aec=" + (aec != null));
            return true;
        }
    }

    private void runReaderLoop(AudioRecord record, int chunkSize) {
        try {
            Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO);
        } catch (Throwable ignored) {}

        short[] chunk = new short[chunkSize];
        while (running) {
            int n;
            try {
                n = record.read(chunk, 0, chunk.length);
            } catch (Throwable t) {
                if (running) {
                    Log.w(TAG, "AudioRecord.read error: " + t.getMessage());
                }
                break;
            }
            if (n > 0) {
                synchronized (ringLock) {
                    int cap = ringBuffer.length;
                    if (cap <= 0) {
                        continue;
                    }
                    int startIdx = 0;
                    int toWrite = n;
                    if (toWrite > cap) {
                        startIdx = toWrite - cap;
                        toWrite = cap;
                    }
                    int overflow = (ringCount + toWrite) - cap;
                    if (overflow > 0) {
                        ringReadPos = (ringReadPos + overflow) % cap;
                        ringCount -= overflow;
                    }
                    int firstPart = Math.min(toWrite, cap - ringWritePos);
                    System.arraycopy(chunk, startIdx, ringBuffer, ringWritePos, firstPart);
                    int secondPart = toWrite - firstPart;
                    if (secondPart > 0) {
                        System.arraycopy(chunk, startIdx + firstPart, ringBuffer, 0, secondPart);
                    }
                    ringWritePos = (ringWritePos + toWrite) % cap;
                    ringCount += toWrite;
                }
            } else if (n < 0) {
                if (!running) {
                    break;
                }
                Log.w(TAG, "AudioRecord.read returned error code: " + n);
                try {
                    Thread.sleep(10);
                } catch (InterruptedException ie) {
                    break;
                }
            }
        }
    }

    private void stopInternal() {
        AudioRecord recordToStop;
        AcousticEchoCanceler aecToRelease;
        Thread threadToJoin;

        synchronized (this) {
            running = false;
            recordToStop = audioRecord;
            audioRecord = null;
            aecToRelease = echoCanceler;
            echoCanceler = null;
            threadToJoin = readerThread;
            readerThread = null;
        }

        if (recordToStop != null) {
            try {
                if (recordToStop.getRecordingState() == AudioRecord.RECORDSTATE_RECORDING) {
                    recordToStop.stop();
                }
            } catch (Throwable ignored) {}
        }

        if (threadToJoin != null) {
            try {
                threadToJoin.join(300);
            } catch (InterruptedException ignored) {
                Thread.currentThread().interrupt();
            }
        }

        if (aecToRelease != null) {
            try {
                aecToRelease.release();
            } catch (Throwable ignored) {}
        }

        if (recordToStop != null) {
            try {
                recordToStop.release();
            } catch (Throwable ignored) {}
        }

        synchronized (ringLock) {
            ringReadPos = 0;
            ringWritePos = 0;
            ringCount = 0;
        }
    }

    @UsedByGodot
    public void stopCapture() {
        synchronized (this) {
            resumeAfterPause = false;
        }
        stopInternal();
    }

    @UsedByGodot
    public boolean isCapturing() {
        return running && audioRecord != null;
    }

    @UsedByGodot
    public int getSampleRate() {
        return activeSampleRate;
    }

    @UsedByGodot
    public int getAvailableFrames() {
        synchronized (ringLock) {
            return ringCount;
        }
    }

    @UsedByGodot
    public byte[] readFramesPcm16(int frameCount) {
        synchronized (ringLock) {
            if (!running || frameCount <= 0 || ringCount < frameCount || ringBuffer.length <= 0) {
                return new byte[0];
            }
            byte[] out = new byte[frameCount * 2];
            int cap = ringBuffer.length;
            int r = ringReadPos;
            for (int i = 0; i < frameCount; i++) {
                short s = ringBuffer[r];
                out[i * 2] = (byte) (s & 0xFF);
                out[i * 2 + 1] = (byte) ((s >> 8) & 0xFF);
                r++;
                if (r == cap) {
                    r = 0;
                }
            }
            ringReadPos = r;
            ringCount -= frameCount;
            return out;
        }
    }

    @UsedByGodot
    public void clearBuffer() {
        synchronized (ringLock) {
            ringReadPos = 0;
            ringWritePos = 0;
            ringCount = 0;
        }
    }

    @Override
    public void onMainPause() {
        super.onMainPause();
        boolean shouldPause = false;
        synchronized (this) {
            if (running) {
                resumeAfterPause = true;
                shouldPause = true;
            }
        }
        if (shouldPause) {
            stopInternal();
        }
    }

    @Override
    public void onMainResume() {
        super.onMainResume();
        boolean shouldRestart;
        int rate;
        synchronized (this) {
            shouldRestart = resumeAfterPause;
            resumeAfterPause = false;
            rate = lastPreferredRate;
        }
        if (shouldRestart) {
            startCapture(rate);
        }
    }

    @Override
    public void onMainDestroy() {
        stopCapture();
        super.onMainDestroy();
    }

    @Override
    public void onGodotTerminating() {
        stopCapture();
        super.onGodotTerminating();
    }
}
