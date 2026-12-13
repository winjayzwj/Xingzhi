import 'package:xingzhi/core/notifications/notification_service.dart';
import 'package:xingzhi/domain/models.dart';

class SilentNotifications implements NotificationService {
  List<ActiveReminder> active = [];
  int warnings = 0;

  @override
  Future<void> cancel(int reminderId) async {}
  @override
  Future<PermissionCapability> getCapability() async =>
      PermissionCapability.available;
  @override
  Future<PermissionCapability> requestPermission() => getCapability();
  @override
  Future<void> sync({
    required List<ActiveReminder> activeReminders,
    Map<String, dynamic> planner = const {},
  }) async {
    active = activeReminders;
  }

  @override
  Future<void> notifyNow({
    required int id,
    required String title,
    required String body,
  }) async {
    warnings++;
  }
}
