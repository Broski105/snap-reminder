import '../l10n/strings.dart';
import 'reminder_plan.dart';

/// The web has no scheduled local notifications. On iPhone, the web app
/// hands each memo to the Calendar app instead (see calendar_export.dart).
class Notifier {
  bool get canSchedule => false;

  Future<void> init({void Function()? onTap}) async {}

  Future<void> requestPermissions() async {}

  Future<void> apply(List<PlannedReminder> plan, S s) async {}
}
