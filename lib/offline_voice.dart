import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// অফলাইন ভয়েস প্যাক: অ্যাপ নিজে ওপেন-সোর্স বাংলা ও কোরিয়ান
/// ভয়েস মডেল নামিয়ে ফোনেই রেখে দেয়। Google-এর ভয়েস প্যাকের
/// ওপর নির্ভর করতে হয় না।
class VoicePack {
  static const _bnFiles = {
    'encoder.onnx':
        'https://huggingface.co/bbbipul/vosk-small-streaming-bn-int8/resolve/main/encoder.int8.onnx',
    'decoder.onnx':
        'https://huggingface.co/bbbipul/vosk-small-streaming-bn-int8/resolve/main/decoder.onnx',
    'joiner.onnx':
        'https://huggingface.co/bbbipul/vosk-small-streaming-bn-int8/resolve/main/joiner.int8.onnx',
    'tokens.txt':
        'https://huggingface.co/bbbipul/vosk-small-streaming-bn-int8/resolve/main/tokens.txt',
  };

  static const _koFiles = {
    'encoder.onnx':
        'https://huggingface.co/kangkyu/icefall-asr-ko-streaming-zipformer-72m/resolve/main/encoder-epoch-99-avg-1-chunk-16-left-128.int8.onnx',
    'decoder.onnx':
        'https://huggingface.co/kangkyu/icefall-asr-ko-streaming-zipformer-72m/resolve/main/decoder-epoch-99-avg-1-chunk-16-left-128.int8.onnx',
    'joiner.onnx':
        'https://huggingface.co/kangkyu/icefall-asr-ko-streaming-zipformer-72m/resolve/main/joiner-epoch-99-avg-1-chunk-16-left-128.int8.onnx',
    'tokens.txt':
        'https://huggingface.co/kangkyu/icefall-asr-ko-streaming-zipformer-72m/resolve/main/tokens.txt',
  };

  static Future<Directory> _dir(bool bn) async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'voicepacks', bn ? 'bn' : 'ko'));
  }

  static Future<bool> ready(bool bn) async {
    final dir = await _dir(bn);
    final files = bn ? _bnFiles : _koFiles;
    for (final name in files.keys) {
      final f = File(p.join(dir.path, name));
      if (!await f.exists() || await f.length() < 1000) return false;
    }
    return true;
  }

  static Future<bool> allReady() async =>
      await ready(true) && await ready(false);

  /// সব ভয়েস প্যাক নামায়। [onProgress] এ অবস্থা ও 0–1 অগ্রগতি যায়।
  static Future<bool> ensure(
      void Function(String status, double progress) onProgress) async {
    var ok = true;
    for (final bn in [true, false]) {
      if (await ready(bn)) continue;
      final dir = await _dir(bn);
      await dir.create(recursive: true);
      final files = bn ? _bnFiles : _koFiles;
      final label = bn ? 'বাংলা' : 'কোরিয়ান';
      var done = 0;
      for (final entry in files.entries) {
        final target = File(p.join(dir.path, entry.key));
        if (await target.exists() && await target.length() >= 1000) {
          done++;
          continue;
        }
        onProgress('$label ভয়েস প্যাক নামানো হচ্ছে…', done / files.length);
        final part = File('${target.path}.part');
        try {
          final client = http.Client();
          final req = http.Request('GET', Uri.parse(entry.value));
          final resp = await client.send(req);
          if (resp.statusCode != 200) {
            ok = false;
            client.close();
            continue;
          }
          final sink = part.openWrite();
          var received = 0;
          final total = resp.contentLength ?? 0;
          await for (final chunk in resp.stream) {
            sink.add(chunk);
            received += chunk.length;
            if (total > 0) {
              onProgress('$label ভয়েস প্যাক নামানো হচ্ছে…',
                  (done + received / total) / files.length);
            }
          }
          await sink.close();
          client.close();
          if (await part.length() < 1000) {
            ok = false;
            continue;
          }
          await part.rename(target.path);
          done++;
        } catch (_) {
          ok = false;
        }
      }
    }
    return ok && await allReady();
  }

  static Future<String> pathOf(bool bn, String name) async {
    final dir = await _dir(bn);
    return p.join(dir.path, name);
  }
}

/// ফোনের ভেতরে চলা অফলাইন ভয়েস শোনার ইঞ্জিন (বাংলা ও কোরিয়ান)।
class OfflineVoice {
  static bool _bindingsReady = false;
  sherpa.OnlineRecognizer? _bnRec;
  sherpa.OnlineRecognizer? _koRec;

  Future<sherpa.OnlineRecognizer?> _recognizer(bool bn) async {
    if (!_bindingsReady) {
      sherpa.initBindings();
      _bindingsReady = true;
    }
    if (bn && _bnRec != null) return _bnRec;
    if (!bn && _koRec != null) return _koRec;
    if (!await VoicePack.ready(bn)) return null;
    try {
      final model = sherpa.OnlineModelConfig(
        transducer: sherpa.OnlineTransducerModelConfig(
          encoder: await VoicePack.pathOf(bn, 'encoder.onnx'),
          decoder: await VoicePack.pathOf(bn, 'decoder.onnx'),
          joiner: await VoicePack.pathOf(bn, 'joiner.onnx'),
        ),
        tokens: await VoicePack.pathOf(bn, 'tokens.txt'),
        modelType: 'zipformer2',
        numThreads: 2,
      );
      final rec = sherpa.OnlineRecognizer(sherpa.OnlineRecognizerConfig(
        model: model,
        decodingMethod: 'greedy_search',
        enableEndpoint: true,
        rule1MinTrailingSilence: 2.4,
        rule2MinTrailingSilence: 1.2,
        rule3MinUtteranceLength: 20,
      ));
      if (bn) {
        _bnRec = rec;
      } else {
        _koRec = rec;
      }
      return rec;
    } catch (_) {
      return null;
    }
  }

  Future<bool> available(bool bn) async => await _recognizer(bn) != null;

  /// মাইক শোনা শুরু করে। [bnOnly] true হলে শুধু বাংলা, false হলে
  /// শুধু কোরিয়ান, null হলে দুটোই (কথোপকথনে ভাষা নিজে চিনবে)।
  /// বাক্য শেষ হলে [onText] ডাকা হয়।
  Future<VoiceSession?> start({
    required bool? bnOnly,
    required void Function(String text, bool fromBn) onText,
    void Function(String partial, bool fromBn)? onPartial,
  }) async {
    final bnRec = bnOnly == false ? null : await _recognizer(true);
    final koRec = bnOnly == true ? null : await _recognizer(false);
    if (bnRec == null && koRec == null) return null;
    final session = VoiceSession._(bnRec, koRec, onText, onPartial);
    final ok = await session._begin();
    return ok ? session : null;
  }
}

class VoiceSession {
  VoiceSession._(this._bnRec, this._koRec, this._onText, this._onPartial);

  final sherpa.OnlineRecognizer? _bnRec;
  final sherpa.OnlineRecognizer? _koRec;
  final void Function(String text, bool fromBn) _onText;
  final void Function(String partial, bool fromBn)? _onPartial;

  final _recorder = AudioRecorder();
  sherpa.OnlineStream? _bnStream;
  sherpa.OnlineStream? _koStream;
  StreamSubscription<Uint8List>? _sub;
  int _carry = -1;
  bool _stopped = false;

  Future<bool> _begin() async {
    try {
      if (!await _recorder.hasPermission()) return false;
      _bnStream = _bnRec?.createStream();
      _koStream = _koRec?.createStream();
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ));
      _sub = stream.listen(_feed, onError: (_) {});
      return true;
    } catch (_) {
      return false;
    }
  }

  Float32List _toSamples(Uint8List bytes) {
    final data = <int>[];
    if (_carry >= 0) data.add(_carry);
    data.addAll(bytes);
    if (data.length.isOdd) {
      _carry = data.removeLast();
    } else {
      _carry = -1;
    }
    final out = Float32List(data.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      var v = data[i * 2] | (data[i * 2 + 1] << 8);
      if (v >= 32768) v -= 65536;
      out[i] = v / 32768.0;
    }
    return out;
  }

  void _feed(Uint8List bytes) {
    if (_stopped) return;
    final samples = _toSamples(bytes);
    if (samples.isEmpty) return;
    _run(_bnRec, _bnStream, samples, true);
    _run(_koRec, _koStream, samples, false);
  }

  void _run(sherpa.OnlineRecognizer? rec, sherpa.OnlineStream? stream,
      Float32List samples, bool fromBn) {
    if (rec == null || stream == null) return;
    try {
      stream.acceptWaveform(samples: samples, sampleRate: 16000);
      while (rec.isReady(stream)) {
        rec.decode(stream);
      }
      final partial = rec.getResult(stream).text.trim();
      if (partial.isNotEmpty) _onPartial?.call(partial, fromBn);
      if (rec.isEndpoint(stream)) {
        final text = rec.getResult(stream).text.trim();
        rec.reset(stream);
        if (text.isNotEmpty) _onText(text, fromBn);
      }
    } catch (_) {}
  }

  Future<void> stop() async {
    _stopped = true;
    await _sub?.cancel();
    try {
      await _recorder.stop();
    } catch (_) {}
    _bnStream?.free();
    _koStream?.free();
  }
}
