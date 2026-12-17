import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

const _liveQuranUrl = 'https://win.holol.com/live/quran/playlist.m3u8';
const _liveSunnahUrl = 'https://win.holol.com/live/sunnah/playlist.m3u8';

class LiveChannelsPage extends StatelessWidget {
  const LiveChannelsPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(12),
    children: [
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text(
          'استمع إلى إذاعة القرآن الكريم وشاهد القنوات الإسلامية مباشرة.',
          style: TextStyle(fontSize: 15, height: 1.7),
        ),
      ),
      _MediaCard(
        icon: Icons.radio,
        title: 'إذاعة القرآن الكريم من السعودية',
        subtitle: 'البث الإذاعي السعودي المباشر',
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const _QuranRadioPlayerPage(
            title: 'إذاعة القرآن الكريم من السعودية',
            streamUrl: 'https://live.kwikmotion.com/sbrksaquranradiolive/srpksaquranradio/playlist.m3u8',
          ),
        )),
      ),
      _MediaCard(
        icon: Icons.radio,
        title: 'إذاعة القرآن الكريم من القاهرة FM',
        subtitle: 'بث إذاعي مباشر على مدار الساعة',
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const _QuranRadioPlayerPage(
            title: 'إذاعة القرآن الكريم من القاهرة FM',
            streamUrl: 'http://n05.radiojar.com/8s5u5tpdtwzuv?rj-ttl=5',
            fallbackUrls: [
              'http://n12.radiojar.com/8s5u5tpdtwzuv?rj-ttl=5',
              'http://n0c.radiojar.com/8s5u5tpdtwzuv?rj-ttl=5',
            ],
          ),
        )),
      ),
      _MediaCard(
        icon: Icons.mosque,
        title: 'قناة القرآن الكريم - الحرم المكي',
        subtitle: 'بث مباشر من المسجد الحرام',
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const _LivePlayerPage(
            title: 'قناة القرآن الكريم - الحرم المكي',
            url: _liveQuranUrl,
          ),
        )),
      ),
      _MediaCard(
        icon: Icons.auto_stories,
        title: 'قناة السنة النبوية - المسجد النبوي',
        subtitle: 'بث مباشر من المسجد النبوي',
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const _LivePlayerPage(
            title: 'قناة السنة النبوية',
            url: _liveSunnahUrl,
          ),
        )),
      ),
    ],
  );
}


class _QuranRadioPlayerPage extends StatefulWidget {
  final String title;
  final String streamUrl;
  final List<String> fallbackUrls;
  const _QuranRadioPlayerPage({required this.title, required this.streamUrl, this.fallbackUrls = const []});

  @override
  State<_QuranRadioPlayerPage> createState() => _QuranRadioPlayerPageState();
}

class _QuranRadioPlayerPageState extends State<_QuranRadioPlayerPage> {
  static final AudioPlayer _sharedPlayer = AudioPlayer();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    Object? lastError;
    for (final url in [widget.streamUrl, ...widget.fallbackUrls]) {
      try {
        await _sharedPlayer.stop();
        await _sharedPlayer.setAudioSource(AudioSource.uri(
          Uri.parse(url),
          tag: MediaItem(
            id: 'radio-${widget.title}',
            album: 'نور الإسلام | Noor Al-Islam',
            title: widget.title,
            artist: 'بث مباشر',
            isLive: true,
            displayTitle: widget.title,
            displaySubtitle: 'بث مباشر — نور الإسلام',
          ),
        ));
        unawaited(_sharedPlayer.play());
        if (mounted) setState(() => _loading = false);
        return;
      } catch (error) {
        lastError = error;
        debugPrint('Radio playback failed for $url: $error');
      }
    }
    if (mounted) setState(() {
      _loading = false;
      _error = 'تعذر تشغيل الإذاعة: $lastError';
    });
  }

  @override
  void dispose() {
    // Keep the plain player alive while navigating within the app.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      backgroundColor: const Color(0xFF493326),
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 58,
              backgroundColor: Color(0xFFE8C77B),
              child: Icon(Icons.radio, size: 62, color: Color(0xFF493326)),
            ),
            const SizedBox(height: 20),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold,
                color: Color(0xFF493326)),
            ),
            const SizedBox(height: 8),
            const Text('بث مباشر عبر الإنترنت', style: TextStyle(fontSize: 14)),
            const SizedBox(height: 24),
            if (_loading) const CircularProgressIndicator(),
            if (_error != null) ...[
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _start,
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
              ),
            ],
            _RecordingControls(
              title: widget.title,
              url: widget.streamUrl,
              isVideo: false,
            ),
            if (!_loading && _error == null)
              StreamBuilder<PlayerState>(
                stream: _sharedPlayer.playerStateStream,
                builder: (context, snapshot) {
                  final playing = snapshot.data?.playing ?? false;
                  return Column(
                    children: [
                      FilledButton.icon(
                        onPressed: () => playing ? _sharedPlayer.pause() : _sharedPlayer.play(),
                        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                        label: Text(playing ? 'إيقاف مؤقت' : 'استئناف البث'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => _sharedPlayer.stop(),
                        icon: const Icon(Icons.stop),
                        label: const Text('إغلاق الراديو'),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    ),
  );
}

class AbdulbasitMuallimPage extends StatelessWidget {
  const AbdulbasitMuallimPage({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.library_music, size: 52, color: Color(0xFF493326)),
          SizedBox(height: 14),
          Text(
            'المصحف المعلم - عبد الباسط عبد الصمد',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: Color(0xFF493326),
            ),
          ),
          SizedBox(height: 10),
          Text(
            'ترديد الأطفال - حفص عن عاصم',
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 12),
          Text(
            'لن نشغّل صفحة خارجية أو إعلانات. جاري تجهيز روابط ملفات الصوت المباشرة حتى يعمل المصحف من مشغّل نور الإسلام نفسه.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.8),
          ),
        ],
      ),
    ),
  );
}

class _MediaCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _MediaCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: CircleAvatar(
        backgroundColor: const Color(0xFFE8C77B),
        child: Icon(icon, color: const Color(0xFF493326)),
      ),
      title: Text(title, style: const TextStyle(
        color: Color(0xFF493326), fontWeight: FontWeight.bold)),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(subtitle),
      ),
      trailing: const Icon(Icons.play_arrow, color: Color(0xFF493326)),
      onTap: onTap,
    ),
  );
}

class _LivePlayerPage extends StatefulWidget {
  final String title;
  final String url;
  const _LivePlayerPage({required this.title, required this.url});

  @override
  State<_LivePlayerPage> createState() => _LivePlayerPageState();
}

class _LivePlayerPageState extends State<_LivePlayerPage> {
  late final VideoPlayerController _player;
  String? _error;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _player = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initialize();
  }

  bool _fullscreen = false;

  Future<void> _toggleFullscreen() async {
    if (_fullscreen) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    if (mounted) setState(() => _fullscreen = !_fullscreen);
  }

  Future<void> _initialize() async {
    try {
      await _player.initialize();
      if (!mounted) return;
      setState(() => _ready = true);
      await _player.play();
    } catch (_) {
      if (mounted) setState(() => _error =
        'تعذر تشغيل البث حاليًا. تحقق من الإنترنت وحاول مرة أخرى.');
    }
  }

  @override
  void dispose() {
    if (_fullscreen) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _fullscreen ? Colors.black : null,
    appBar: _fullscreen ? null : AppBar(
      title: Text(widget.title),
      backgroundColor: const Color(0xFF493326),
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: _error != null
        ? Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off, size: 44),
                const SizedBox(height: 12),
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () {
                    setState(() { _error = null; _ready = false; });
                    _initialize();
                  },
                  child: const Text('إعادة المحاولة'),
                ),
              ],
            ),
          )
        : !_ready
          ? const CircularProgressIndicator()
          : SizedBox.expand(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Center(
                    child: AspectRatio(
                      aspectRatio: _player.value.aspectRatio,
                      child: VideoPlayer(_player),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: VideoProgressIndicator(
                      _player,
                      allowScrubbing: false,
                      colors: const VideoProgressColors(
                        playedColor: Color(0xFFE8C77B),
                        bufferedColor: Colors.white38,
                        backgroundColor: Colors.black26,
                      ),
                    ),
                  ),
                  Center(
                    child: IconButton.filled(
                      iconSize: 38,
                      onPressed: () => setState(() {
                        _player.value.isPlaying
                          ? _player.pause()
                          : _player.play();
                      }),
                      icon: Icon(_player.value.isPlaying
                        ? Icons.pause : Icons.play_arrow),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 24,
                    child: _RecordingControls(
                      title: widget.title,
                      url: widget.url,
                      isVideo: true,
                    ),
                  ),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: SafeArea(
                      child: IconButton.filled(
                        tooltip: _fullscreen ? 'إنهاء ملء الشاشة' : 'ملء الشاشة',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.black54,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _toggleFullscreen,
                        icon: Icon(_fullscreen
                          ? Icons.fullscreen_exit
                          : Icons.fullscreen),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    ),
  );
}


class _RecordingControls extends StatefulWidget {
  final String title;
  final String url;
  final bool isVideo;
  const _RecordingControls({
    required this.title,
    required this.url,
    required this.isVideo,
  });

  @override
  State<_RecordingControls> createState() => _RecordingControlsState();
}

class _RecordingControlsState extends State<_RecordingControls> {
  static const MethodChannel _channel = MethodChannel('noor_adhan_background');
  bool _recording = false;
  bool _busy = false;
  String? _message;

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() { _busy = true; _message = null; });
    try {
      if (_recording) {
        await _channel.invokeMethod('stopLiveRecording', {'id': widget.title});
        if (mounted) setState(() { _recording = false; _message = 'تم إيقاف التسجيل وحفظ الملف في مجلد Download/Noor Al-Islam'; });
      } else {
        await _channel.invokeMethod('startLiveRecording', {
          'id': widget.title,
          'title': widget.title,
          'url': widget.url,
          'isVideo': widget.isVideo,
        });
        if (mounted) setState(() { _recording = true; _message = 'التسجيل يعمل في الخلفية'; });
      }
    } on PlatformException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'تعذر بدء التسجيل');
    } catch (_) {
      if (mounted) setState(() => _message = 'تعذر تنفيذ أمر التسجيل');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: _recording ? Colors.red.shade800 : const Color(0xFF493326),
            foregroundColor: Colors.white,
          ),
          onPressed: _busy ? null : _toggle,
          icon: _busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Icon(_recording ? Icons.stop_circle : Icons.fiber_manual_record),
          label: Text(_recording ? 'إيقاف التسجيل وحفظ الملف' : 'بدء تسجيل هذا البث'),
        ),
      ),
      if (_message != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(_message!, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12)),
        ),
    ],
  );
}
