import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/layout_tokens.dart';

/// '앱 정보': where each piece of data comes from, the privacy policy, and
/// open-source licenses.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const privacyAsset = 'assets/legal/privacy_ko.md';

  /// (what the app shows, who provides it)
  static const sources = <(String, String)>[
    ('걷기길 코스 · 주변 음식점', '한국관광공사 (두루누비, TourAPI)'),
    ('날씨', '기상청 단기예보'),
    ('해·달 뜨는 시각, 달 모양', '한국천문연구원'),
    ('물때', '국립해양조사원 조석예보'),
    (
      '새 관찰 기록',
      'GBIF.org에 공개된 기록 (CC0, CC BY 4.0). '
          'EOD – eBird Observation Dataset, Cornell Lab of Ornithology 등. '
          '최근 5년간 이맘때의 기록이며 실시간 정보가 아닙니다.',
    ),
    ('새 이름 · 설명 · 사진', '위키데이터, 위키백과 (CC BY-SA)'),
    (
      '밤하늘 밝기',
      'World Atlas of Artificial Night Sky Brightness (2015) 기반 추정치',
    ),
    ('지도', '© OpenStreetMap contributors, Esri'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('앱 정보')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text('데이터 출처', style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final (what, who) in sources)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(what, style: text.bodyMedium),
                  Text(
                    who,
                    style: text.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            '관찰 적합도 점수는 위 데이터로 앱이 계산한 참고 값이며, '
            '각 기관이 제공하는 점수가 아닙니다.',
            style: text.bodySmall,
          ),
          const Divider(height: 40),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('개인정보처리방침'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const _PrivacyScreen()),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('오픈소스 라이선스'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () =>
                showLicensePage(context: context, applicationName: '위를봐요'),
          ),
        ],
      ),
    );
  }
}

class _PrivacyScreen extends StatefulWidget {
  const _PrivacyScreen();

  @override
  State<_PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<_PrivacyScreen> {
  late final Future<String> _policy = rootBundle.loadString(
    AboutScreen.privacyAsset,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('개인정보처리방침')),
      body: FutureBuilder<String>(
        future: _policy,
        builder: (context, snapshot) => SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: SelectableText(_plain(snapshot.data ?? '')),
        ),
      ),
    );
  }

  /// The policy file is Markdown so GitHub renders it; drop the markers here.
  static String _plain(String markdown) => markdown
      .replaceAll(RegExp(r'^#+ ', multiLine: true), '')
      .replaceAll('**', '');
}
