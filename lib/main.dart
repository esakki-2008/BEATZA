import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const beatzaBackground = Color(0xFF090910);
const beatzaSurface = Color(0xFF151521);
const beatzaPurple = Color(0xFF9B5CFF);
const beatzaCyan = Color(0xFF35D9E8);

void main() {
  runApp(const BeatzaApp());
}

class BeatzaApp extends StatelessWidget {
  const BeatzaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: beatzaBackground,
      colorScheme: const ColorScheme.dark(
        primary: beatzaPurple,
        secondary: beatzaCyan,
        surface: beatzaSurface,
      ),
    );

    return MaterialApp(
      title: 'BEATZA',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        textTheme: GoogleFonts.poppinsTextTheme(base.textTheme),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: const Color(0xFF101019),
          indicatorColor: beatzaPurple.withValues(alpha: 0.2),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            return TextStyle(
              fontSize: 11,
              color: states.contains(WidgetState.selected)
                  ? beatzaCyan
                  : Colors.white54,
              fontWeight: FontWeight.w600,
            );
          }),
        ),
      ),
      home: const BeatzaShell(),
    );
  }
}

class BeatzaShell extends StatefulWidget {
  const BeatzaShell({super.key});

  @override
  State<BeatzaShell> createState() => _BeatzaShellState();
}

class _BeatzaShellState extends State<BeatzaShell> {
  int _tab = 0;
  bool _playing = false;
  int _category = 0;

  final _categories = const ['For You', 'Tamil', 'Hindi', 'Telugu', 'Malayalam'];

  void _togglePlayback() => setState(() => _playing = !_playing);

  @override
  Widget build(BuildContext context) {
    final pages = [
      _homePage(),
      _searchPage(),
      _libraryPage(),
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _tab, children: pages),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _miniPlayer(),
          NavigationBar(
            height: 66,
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded, color: beatzaCyan),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.search_rounded),
                label: 'Search',
              ),
              NavigationDestination(
                icon: Icon(Icons.library_music_outlined),
                label: 'Library',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _homePage() {
    return CustomScrollView(
      key: const PageStorageKey('beatza-home'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              _brandHeader(),
              const SizedBox(height: 28),
              Text(
                'YOUR MUSIC. YOUR WORLD.',
                style: TextStyle(
                  color: beatzaCyan.withValues(alpha: 0.9),
                  fontSize: 10,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 7),
              Text(
                'Feel the rhythm.',
                style: GoogleFonts.poppins(
                  fontSize: 27,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Discover something you love today.',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.55)),
              ),
              const SizedBox(height: 20),
              _searchPrompt(),
              const SizedBox(height: 22),
              _categorySelector(),
              const SizedBox(height: 27),
              _sectionHeading('Featured for you', 'Made for your vibe'),
              const SizedBox(height: 14),
              _featuredCard(),
              const SizedBox(height: 28),
              _sectionHeading('Made for your mood', 'Explore your sound'),
              const SizedBox(height: 14),
              _moodCards(),
              const SizedBox(height: 28),
              _sectionHeading('Tamil hits', 'A little more of home'),
              const SizedBox(height: 12),
              _songRows(),
              const SizedBox(height: 25),
              _sectionHeading('Your shortcuts', 'Pick up where you left off'),
              const SizedBox(height: 12),
              _shortcutCards(),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _brandHeader() {
    return Row(
      children: [
        Container(
          height: 43,
          width: 43,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [beatzaPurple, beatzaCyan],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 27),
        ),
        const SizedBox(width: 11),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'BEATZA',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
            Text(
              'FEEL EVERY BEAT.',
              style: GoogleFonts.poppins(
                fontSize: 8,
                letterSpacing: 2,
                color: beatzaCyan,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const Spacer(),
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => _showMessage('Notifications will be available soon.'),
          icon: const Icon(Icons.notifications_none_rounded),
          style: IconButton.styleFrom(backgroundColor: beatzaSurface),
        ),
        const SizedBox(width: 7),
        const CircleAvatar(
          radius: 18,
          backgroundColor: Color(0xFF302344),
          child: Icon(Icons.person_outline_rounded, color: beatzaCyan),
        ),
      ],
    );
  }

  Widget _searchPrompt() {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => setState(() => _tab = 1),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
        decoration: BoxDecoration(
          color: beatzaSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded, color: beatzaCyan),
            const SizedBox(width: 11),
            Text(
              'Search songs, artists, albums...',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categorySelector() {
    return SizedBox(
      height: 39,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final selected = _category == index;
          return ChoiceChip(
            label: Text(_categories[index]),
            selected: selected,
            onSelected: (_) => setState(() => _category = index),
            showCheckmark: false,
            selectedColor: beatzaPurple,
            backgroundColor: beatzaSurface,
            side: BorderSide(
              color: selected ? beatzaPurple : Colors.white.withValues(alpha: 0.07),
            ),
            labelStyle: TextStyle(
              color: selected ? Colors.white : Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          );
        },
      ),
    );
  }

  Widget _sectionHeading(String title, String subtitle) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(subtitle, style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.45))),
            ],
          ),
        ),
        TextButton(
          onPressed: () => _showMessage('More music is coming soon.'),
          child: const Text('See all', style: TextStyle(color: beatzaCyan, fontSize: 11)),
        ),
      ],
    );
  }

  Widget _featuredCard() {
    return Container(
      height: 190,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF482078), Color(0xFF20204A), Color(0xFF103541)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -15,
            top: 3,
            child: Icon(Icons.album_rounded, size: 150, color: Colors.white.withValues(alpha: 0.08)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'THE BEATZA MIX',
                style: TextStyle(color: beatzaCyan, fontSize: 9, letterSpacing: 2, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your daily\nsoundtrack.',
                style: TextStyle(fontSize: 25, height: 1.2, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 13),
              FilledButton.icon(
                onPressed: _togglePlayback,
                icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(_playing ? 'Pause preview' : 'Play preview'),
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF171326),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _moodCards() {
    final moods = [
      (title: 'Chill Vibes', icon: Icons.nightlight_round, color: const Color(0xFF49336F)),
      (title: 'Feel Good', icon: Icons.wb_sunny_rounded, color: const Color(0xFF74452D)),
      (title: 'Heart Touch', icon: Icons.favorite_rounded, color: const Color(0xFF71334C)),
    ];

    return SizedBox(
      height: 118,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: moods.length,
        separatorBuilder: (_, __) => const SizedBox(width: 11),
        itemBuilder: (context, index) {
          final mood = moods[index];
          return Container(
            width: 126,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: mood.color, borderRadius: BorderRadius.circular(17)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(mood.icon, color: Colors.white, size: 25),
                Text(mood.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _songRows() {
    final songs = [
      (title: 'Why This Kolaveri Di', artist: 'Anirudh Ravichander', icon: Icons.graphic_eq_rounded),
      (title: 'Arabic Kuthu', artist: 'Anirudh Ravichander', icon: Icons.music_note_rounded),
      (title: 'Munbe Vaa', artist: 'Shreya Ghoshal', icon: Icons.favorite_rounded),
    ];

    return Column(
      children: songs.map((song) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 11),
          child: Row(
            children: [
              Container(
                height: 49,
                width: 49,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(colors: [Color(0xFF49316B), Color(0xFF17606B)]),
                ),
                child: Icon(song.icon, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text(song.artist, style: TextStyle(fontSize: 10, color: Colors.white.withValues(alpha: 0.48))),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Play preview',
                onPressed: _togglePlayback,
                icon: const Icon(Icons.play_circle_outline_rounded, color: beatzaCyan, size: 27),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _shortcutCards() {
    return Row(
      children: [
        Expanded(child: _shortcut('Liked Songs', Icons.favorite_rounded)),
        const SizedBox(width: 11),
        Expanded(child: _shortcut('Tamil Classics', Icons.album_rounded)),
      ],
    );
  }

  Widget _shortcut(String title, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(15)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: beatzaPurple, size: 24),
          const SizedBox(height: 11),
          Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _miniPlayer() {
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF20202D),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: [
          Container(
            height: 37,
            width: 37,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              gradient: const LinearGradient(colors: [beatzaPurple, beatzaCyan]),
            ),
            child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ready for your next track?', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                Text('BEATZA preview player', style: TextStyle(fontSize: 9, color: Colors.white54)),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: _togglePlayback,
            icon: Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: beatzaCyan),
          ),
        ],
      ),
    );
  }

  Widget _searchPage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Search', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text('Find songs, artists and sounds.', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
          const SizedBox(height: 20),
          TextField(
            decoration: InputDecoration(
              hintText: 'What do you want to listen to?',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
              prefixIcon: const Icon(Icons.search_rounded, color: beatzaCyan),
              filled: true,
              fillColor: beatzaSurface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 25),
          const Text('Browse languages', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 13),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: ['Tamil', 'Hindi', 'Telugu', 'Malayalam', 'Marathi', 'English'].map((language) {
              return Chip(
                label: Text(language),
                backgroundColor: beatzaSurface,
                side: BorderSide.none,
                labelStyle: const TextStyle(fontSize: 11),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          Text('Your next favourite song is waiting.', style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12)),
        ],
      ),
    );
  }

  Widget _libraryPage() {
    final items = [
      (title: 'Liked Songs', subtitle: 'Songs you love', icon: Icons.favorite_border_rounded),
      (title: 'Your Playlists', subtitle: 'Your personal collections', icon: Icons.queue_music_rounded),
      (title: 'Downloads', subtitle: 'Music available offline', icon: Icons.download_rounded),
      (title: 'Recently Played', subtitle: 'Continue listening', icon: Icons.history_rounded),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Your Library', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Text('Your music collection, all in one place.', style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 12)),
          const SizedBox(height: 22),
          ...items.map((item) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(color: beatzaSurface, borderRadius: BorderRadius.circular(12)),
                  child: Icon(item.icon, color: beatzaCyan),
                ),
                title: Text(item.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                subtitle: Text(item.subtitle, style: const TextStyle(fontSize: 10, color: Colors.white54)),
                trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38),
                onTap: () => _showMessage('${item.title} will be implemented in a later milestone.'),
              )),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}
