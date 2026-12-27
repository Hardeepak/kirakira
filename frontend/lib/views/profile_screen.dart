import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_state.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'KK';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  void _showEditProfileSheet() {
    final nameCtrl = TextEditingController(text: ApiService.currentUserName);
    final ageCtrl = TextEditingController(
      text: ApiService.currentUserAge.toString(),
    );
    final goalCtrl = TextEditingController(
      text: ApiService.currentTargetSavings.toStringAsFixed(0),
    );
    int selectedEdu = ApiService.currentUserEducation;
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border(ctx),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Edit Profile',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(ctx),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Full Name',
                          prefixIcon: Icon(Icons.person_outline),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter your name'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: ageCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Age',
                                prefixIcon: Icon(Icons.cake_outlined),
                              ),
                              validator: (v) {
                                final val = int.tryParse(v ?? '');
                                return (val == null || val < 15 || val > 99)
                                    ? 'Valid age'
                                    : null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: goalCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Savings Goal (RM)',
                              ),
                              validator: (v) =>
                                  (double.tryParse(v ?? '') ?? -1) < 0
                                      ? 'RM >= 0'
                                      : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: selectedEdu,
                        decoration: const InputDecoration(
                          labelText: 'Education Level',
                          prefixIcon: Icon(Icons.school_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(value: 1, child: Text('Graduate')),
                          DropdownMenuItem(value: 2, child: Text('University')),
                          DropdownMenuItem(value: 3, child: Text('High School')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModalState(() => selectedEdu = v);
                        },
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          await ApiService.updateUserProfile(
                            name: nameCtrl.text.trim(),
                            age: int.parse(ageCtrl.text),
                            education: selectedEdu,
                            targetSavings: double.parse(goalCtrl.text),
                          );
                          if (!ctx.mounted) return;
                          Navigator.of(ctx).pop();
                          if (!mounted) return;
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Profile updated'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: const Text('Save Changes'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showModelSelectionSheet(AppStateNotifier appState) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final selected = appState.preferredModel;
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border(ctx),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'AI Optimization Model',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(ctx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Choose how KiraKira allocates your extra repayment funds after covering all mandatory minimums.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary(ctx),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Option 1: Linear Programming (Optimal)
                  _ModelOptionCard(
                    title: 'Linear Programming (Recommended)',
                    badge: 'Max Savings',
                    description:
                        'Uses exact mathematical optimization to target your highest-interest loans first (like 18% credit cards).',
                    benefit:
                        'Benefit: Minimizes total interest paid and gets you debt-free in the shortest time.',
                    isSelected: selected == 'optimal',
                    onTap: () async {
                      appState.setPreferredModel('optimal');
                      setModalState(() {});
                      await ApiService.updateUserProfile(
                        name: ApiService.currentUserName,
                        age: ApiService.currentUserAge,
                        education: ApiService.currentUserEducation,
                        targetSavings: ApiService.currentTargetSavings,
                        preferredModel: 'optimal',
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                  const SizedBox(height: 12),

                  // Option 2: Greedy Snowball (Psychological)
                  _ModelOptionCard(
                    title: 'Greedy Snowball',
                    badge: 'Quick Wins',
                    description:
                        'Focuses your extra payments on the smallest loan balance first regardless of interest rate.',
                    benefit:
                        'Benefit: Clears individual loan accounts faster to build motivation and momentum.',
                    isSelected: selected == 'snowball',
                    onTap: () async {
                      appState.setPreferredModel('snowball');
                      setModalState(() {});
                      await ApiService.updateUserProfile(
                        name: ApiService.currentUserName,
                        age: ApiService.currentUserAge,
                        education: ApiService.currentUserEducation,
                        targetSavings: ApiService.currentTargetSavings,
                        preferredModel: 'snowball',
                      );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showReminderDaySheet(
    AppStateNotifier appState, {
    required bool isCheckin,
  }) {
    int chosenDay = isCheckin ? appState.checkinDay : appState.reminderDay;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border(ctx),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isCheckin
                        ? 'Monthly Update Reminder'
                        : 'Monthly Payment Reminder',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(ctx),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isCheckin
                        ? 'Pick one day each month (9:00 AM) to remind you to update this month\'s income & expenses.'
                        : 'Pick one day each month (9:00 AM) to receive an Android notification reminding you to pay your loans.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary(ctx),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 28,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemBuilder: (_, idx) {
                      final day = idx + 1;
                      final isSelected = day == chosenDay;
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setModalState(() => chosenDay = day),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: isSelected ? AppColors.heroGradient : null,
                            color: isSelected ? null : AppColors.bg(ctx),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.transparent
                                  : AppColors.border(ctx),
                            ),
                          ),
                          child: Text(
                            '$day',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textPrimary(ctx),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            if (isCheckin) {
                              await NotificationService
                                  .showInstantTestCheckinReminder(
                                dayOfMonth: chosenDay,
                              );
                            } else {
                              await NotificationService.showInstantTestReminder(
                                dayOfMonth: chosenDay,
                              );
                            }
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Test notification sent!'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                          ),
                          label: const Text('Test Alert'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () async {
                            if (isCheckin) {
                              appState.setCheckinDay(chosenDay);
                              appState.setCheckinReminders(true);
                              await NotificationService
                                  .scheduleMonthlyCheckinReminder(
                                dayOfMonth: chosenDay,
                              );
                              await ApiService.updateUserProfile(
                                name: ApiService.currentUserName,
                                age: ApiService.currentUserAge,
                                education: ApiService.currentUserEducation,
                                targetSavings: ApiService.currentTargetSavings,
                                checkinReminders: true,
                                checkinDay: chosenDay,
                              );
                            } else {
                              appState.setReminderDay(chosenDay);
                              appState.setPaymentReminders(true);
                              await NotificationService
                                  .scheduleMonthlyPaymentReminder(
                                dayOfMonth: chosenDay,
                              );
                              await ApiService.updateUserProfile(
                                name: ApiService.currentUserName,
                                age: ApiService.currentUserAge,
                                education: ApiService.currentUserEducation,
                                targetSavings: ApiService.currentTargetSavings,
                                paymentReminders: true,
                                reminderDay: chosenDay,
                              );
                            }
                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  isCheckin
                                      ? 'Monthly update reminder set for the ${NotificationService.ordinal(chosenDay)} at 9:00 AM'
                                      : 'Payment reminder set for the ${NotificationService.ordinal(chosenDay)} at 9:00 AM',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          child: const Text('Save Day'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showChangePasswordSheet() {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border(ctx),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Change Password',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(ctx),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: currentCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Current Password',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Enter current password' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: newCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'New Password',
                      prefixIcon: Icon(Icons.lock_reset_outlined),
                    ),
                    validator: (v) => (v == null || v.length < 6)
                        ? 'Minimum 6 characters'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: confirmCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirm New Password',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                    ),
                    validator: (v) => v != newCtrl.text
                        ? 'Passwords do not match'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) return;
                      final ok = await ApiService.changePassword(
                        currentPassword: currentCtrl.text,
                        newPassword: newCtrl.text,
                      );
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Password updated successfully'
                                : 'Could not update password',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    child: const Text('Update Password'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateNotifier>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final modelLabel = appState.preferredModel == 'snowball'
        ? 'Greedy Snowball'
        : 'Linear Programming';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
        children: [
          Text(
            'Profile & Settings',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary(context),
            ),
          ),
          const SizedBox(height: 16),

          // Box 1: Dark Slate-Teal Identity Card (No "KiraKira Member ID")
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.idCardGradient,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.secondary.withValues(alpha: 0.6),
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _initials(ApiService.currentUserName),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ApiService.currentUserName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            ApiService.currentUserEmail.isEmpty
                                ? 'user@kirakira.app'
                                : ApiService.currentUserEmail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Material(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _showEditProfileSheet,
                        child: const Padding(
                          padding: EdgeInsets.all(9),
                          child: Icon(
                            Icons.edit_outlined,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _IdPill(label: '${ApiService.currentUserAge} yrs'),
                    _IdPill(
                      label: ApiService.educationLabel(
                        ApiService.currentUserEducation,
                      ),
                    ),
                    _IdPill(
                      label:
                          'Goal: RM ${ApiService.currentTargetSavings.toStringAsFixed(0)}/mth',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Box 2: Unified Settings Card
          Container(
            decoration: BoxDecoration(
              color: AppColors.card(context),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border(context)),
              boxShadow: isDark
                  ? []
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.03),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Column(
              children: [
                // 1. AI Optimization Model
                _SettingsTile(
                  icon: Icons.auto_awesome_outlined,
                  title: 'AI Optimization Model',
                  subtitle: modelLabel,
                  onTap: () => _showModelSelectionSheet(appState),
                ),
                Divider(height: 1, color: AppColors.border(context)),

                // 2. Change Password
                _SettingsTile(
                  icon: Icons.lock_outline,
                  title: 'Change Password',
                  subtitle: 'Update your account password',
                  onTap: _showChangePasswordSheet,
                ),
                Divider(height: 1, color: AppColors.border(context)),

                // 3. Dark Mode Toggle
                _SettingsSwitchTile(
                  icon: Icons.dark_mode_outlined,
                  title: 'Dark Mode',
                  subtitle: appState.isDarkMode ? 'Night theme active' : 'Day theme active',
                  value: appState.isDarkMode,
                  onChanged: (val) async {
                    appState.setDarkMode(val);
                    await ApiService.updateUserProfile(
                      name: ApiService.currentUserName,
                      age: ApiService.currentUserAge,
                      education: ApiService.currentUserEducation,
                      targetSavings: ApiService.currentTargetSavings,
                      darkMode: val,
                    );
                  },
                ),
                Divider(height: 1, color: AppColors.border(context)),

                // 4. Payment Reminders Toggle (Turning ON immediately opens Date Picker!)
                _SettingsSwitchTile(
                  icon: Icons.notifications_none_rounded,
                  title: 'Payment Reminders',
                  subtitle: appState.paymentReminders
                      ? 'Every ${NotificationService.ordinal(appState.reminderDay)} of the month • 9:00 AM'
                      : 'Off • Toggle on to choose a day',
                  value: appState.paymentReminders,
                  onTap: () => _showReminderDaySheet(appState, isCheckin: false),
                  onChanged: (val) async {
                    appState.setPaymentReminders(val);
                    if (val) {
                      await NotificationService.scheduleMonthlyPaymentReminder(
                        dayOfMonth: appState.reminderDay,
                      );
                      if (mounted) {
                        _showReminderDaySheet(appState, isCheckin: false);
                      }
                    } else {
                      await NotificationService.cancelPaymentReminders();
                    }
                    await ApiService.updateUserProfile(
                      name: ApiService.currentUserName,
                      age: ApiService.currentUserAge,
                      education: ApiService.currentUserEducation,
                      targetSavings: ApiService.currentTargetSavings,
                      paymentReminders: val,
                      reminderDay: appState.reminderDay,
                    );
                  },
                ),
                Divider(height: 1, color: AppColors.border(context)),

                // 4B. Monthly Update Reminder (Remind user every month to update monthly info)
                _SettingsSwitchTile(
                  icon: Icons.calendar_month_outlined,
                  title: 'Monthly Update Reminder',
                  subtitle: appState.checkinReminders
                      ? 'Every ${NotificationService.ordinal(appState.checkinDay)} • Update monthly info'
                      : 'Off • Toggle on to choose a day',
                  value: appState.checkinReminders,
                  onTap: () => _showReminderDaySheet(appState, isCheckin: true),
                  onChanged: (val) async {
                    appState.setCheckinReminders(val);
                    if (val) {
                      await NotificationService.scheduleMonthlyCheckinReminder(
                        dayOfMonth: appState.checkinDay,
                      );
                      if (mounted) {
                        _showReminderDaySheet(appState, isCheckin: true);
                      }
                    } else {
                      await NotificationService.cancelCheckinReminders();
                    }
                    await ApiService.updateUserProfile(
                      name: ApiService.currentUserName,
                      age: ApiService.currentUserAge,
                      education: ApiService.currentUserEducation,
                      targetSavings: ApiService.currentTargetSavings,
                      checkinReminders: val,
                      checkinDay: appState.checkinDay,
                    );
                  },
                ),
                Divider(height: 1, color: AppColors.border(context)),

                // 5. App Guide & Tips (TnG-style on-page tour)
                _SettingsTile(
                  icon: Icons.help_outline_rounded,
                  title: 'App Guide & Tips',
                  subtitle: 'Interactive on-page walkthrough',
                  onTap: () {
                    appState.startCoachTour();
                  },
                ),
                Divider(height: 1, color: AppColors.border(context)),

                // 6. Cloud Sync Status
                _SettingsTile(
                  icon: ApiService.offlineMode
                      ? Icons.cloud_off_outlined
                      : Icons.cloud_done_outlined,
                  title: 'Cloud Sync',
                  subtitle: ApiService.offlineMode
                      ? 'Offline cache active • Tap to reconnect'
                      : 'Connected to KiraKira Cloud',
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: (ApiService.offlineMode
                              ? AppColors.warningOrange
                              : AppColors.savingGreen)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      ApiService.offlineMode ? 'Offline' : 'Online',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: ApiService.offlineMode
                            ? AppColors.warningOrange
                            : AppColors.savingGreen,
                      ),
                    ),
                  ),
                  onTap: () {
                    setState(() {
                      ApiService.offlineMode = !ApiService.offlineMode;
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ApiService.offlineMode
                              ? 'Switched to Offline Mode'
                              : 'Reconnected to KiraKira Cloud',
                        ),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Log Out Button
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.expenseRed,
              side: BorderSide(
                color: AppColors.expenseRed.withValues(alpha: 0.45),
              ),
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () {
              ApiService.logout();
              appState.dismissCoachTour();
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const AuthScreen()),
              );
            },
            icon: const Icon(Icons.logout_rounded, size: 19),
            label: const Text(
              'Log Out',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdPill extends StatelessWidget {
  final String label;
  const _IdPill({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary(context),
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary(context),
        ),
      ),
      trailing: trailing ??
          Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textSecondary(context),
          ),
      onTap: onTap,
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onTap;

  const _SettingsSwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: AppColors.primary, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary(context),
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary(context),
        ),
      ),
      trailing: Switch(
        value: value,
        activeTrackColor: AppColors.primary.withValues(alpha: 0.4),
        activeThumbColor: AppColors.primary,
        onChanged: onChanged,
      ),
    );
  }
}

class _ModelOptionCard extends StatelessWidget {
  final String title;
  final String badge;
  final String description;
  final String benefit;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModelOptionCard({
    required this.title,
    required this.badge,
    required this.description,
    required this.benefit,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.09)
              : AppColors.bg(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border(context),
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textSecondary(context),
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary(context),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textSecondary(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              benefit,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
