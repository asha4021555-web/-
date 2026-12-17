import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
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
            streamUrl: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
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
  const _QuranRadioPlayerPage({required this.title, required this.streamUrl});

  @override
  State<_QuranRadioPlayerPage> createState() => _QuranRadioPlayerPageState();
}

class _QuranRadioPlayerPageState extends State<_QuranRadioPlayerPage> {
  static AudioPlayer? _sharedPlayer;
  static Future<void>? _backgroundInitialization;

  static Future<AudioPlayer> _getPlayer() async {
    _backgroundInitialization ??= JustAudioBackground.init(
      androidNotificationChannelId: 'com.nooralislam.radio',
      androidNotificationChannelName: 'إذاعة نور الإسلام',
      androidNotificationOngoing: true,
    );
    await _backgroundInitialization;
    // Create AudioPlayer only after AudioService has installed its handler.
    return _sharedPlayer ??= AudioPlayer();
  }
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final player = await _getPlayer();
      await player.setAudioSource(AudioSource.uri(
        Uri.parse(widget.streamUrl),
        tag: MediaItem(id: widget.streamUrl, title: widget.title, artist: 'موسوعة نور الإسلام'),
      ));
      await player.play();
      if (mounted) setState(() => _loading = false);
    } catch (error) {
      debugPrint('Radio playback failed: $error');
      if (mounted) setState(() {
        _loading = false;
        _error = 'تعذر تشغيل الإذاعة: $error';
      });
    }
  }

  @override
  void dispose() {
    // Keep the shared player alive; just_audio_background owns playback
    // while the user leaves this page or locks the screen.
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
            if (!_loading && _error == null)
              StreamBuilder<PlayerState>(
                stream: _sharedPlayer!.playerStateStream,
                builder: (context, snapshot) {
                  final playing = snapshot.data?.playing ?? false;
                  return FilledButton.icon(
                    onPressed: () => playing ? _sharedPlayer!.pause() : _sharedPlayer!.play(),
                    icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                    label: Text(playing ? 'إيقاف مؤقت' : 'استئناف البث'),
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
    _player.dispose();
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
          : AspectRatio(
              aspectRatio: _player.value.aspectRatio,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  VideoPlayer(_player),
                  VideoProgressIndicator(
                    _player,
                    allowScrubbing: false,
                    colors: const VideoProgressColors(
                      playedColor: Color(0xFFE8C77B),
                      bufferedColor: Colors.white38,
                      backgroundColor: Colors.black26,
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
                ],
              ),
            ),
    ),
  );
}
