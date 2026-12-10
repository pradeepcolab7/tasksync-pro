// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'TaskSync Pro';

  @override
  String get tagline =>
      'स्मार्ट योजना बनाएं। साथ मिलकर काम करें। अधिक हासिल करें।';

  @override
  String get navDashboard => 'डैशबोर्ड';

  @override
  String get navTasks => 'कार्य';

  @override
  String get navCalendar => 'कैलेंडर';

  @override
  String get navProjects => 'प्रोजेक्ट्स';

  @override
  String get navMore => 'अधिक';

  @override
  String get quickAdd => 'त्वरित जोड़ें';

  @override
  String get todayTasks => 'आज के कार्य';

  @override
  String get overdueTasks => 'विलंबित कार्य';

  @override
  String get upcomingTasks => 'आगामी कार्य';

  @override
  String get completedTasks => 'पूर्ण कार्य';

  @override
  String get syncStatus => 'सिंक स्थिति';

  @override
  String get lastBackup => 'अंतिम GitHub बैकअप';

  @override
  String get offlineMode => 'ऑफ़लाइन मोड';

  @override
  String get onlineSynced => 'सिंक हो गया';

  @override
  String get settings => 'सेटिंग्स';

  @override
  String get language => 'भाषा';

  @override
  String get theme => 'थीम';
}
