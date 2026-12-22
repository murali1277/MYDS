import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/runtime_theme.dart';
import 'package:flutter/services.dart';
import '../screens/cc_collaboration_screen.dart';
import 'package:cine_connect/screens/account_settings_screen.dart';
import 'package:cine_connect/screens/my_subscriptions_screen.dart';
import 'package:cine_connect/screens/feature_page.dart';
import 'package:cine_connect/screens/app_details_screen.dart';

/// The approved Cine Connect masthead is a single asset, not a reconstructed
/// wordmark. Both shell pages and pushed pages use this exact AppBar.
class CineConnectAppHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const CineConnectAppHeader({
    super.key,
    this.onBack,
    this.onNotifications,
    this.onChangeLanguage,
    this.onOpenMessages,
    this.onSignOut,
    this.onReportContent,
    this.onBlockUser,
  });

  final VoidCallback? onBack;
  final VoidCallback? onNotifications;
  final VoidCallback? onChangeLanguage;
  final VoidCallback? onOpenMessages;
  final VoidCallback? onSignOut;
  final VoidCallback? onReportContent;
  final VoidCallback? onBlockUser;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final runtime = RuntimeTheme.of(context);
    final surface = runtime?.color('surface') ?? const Color(0xFF15101A);
    final foreground = runtime?.color('text') ?? Colors.white;
    final muted = runtime?.color('text') ?? Colors.white70;
    TextStyle menuStyle(TextStyle original) => runtime?.style('menu', original) ?? original;
    return AppBar(
        backgroundColor: surface,
        foregroundColor: runtime == null ? null : foreground,
        systemOverlayStyle: runtime == null ? null : (surface.computeLuminance() > 0.45 ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light),
        automaticallyImplyLeading: false,
        leading: onBack == null
            ? null
            : IconButton(
                tooltip: 'Back',
                onPressed: onBack,
                icon: Icon(Icons.arrow_back, color: foreground),
              ),
        titleSpacing: onBack == null ? 4 : 0,
        // Keep the AppBar height unchanged. Preserve the logo's aspect ratio
        // so the lettering and circular mark cannot be squashed.
        // title: SizedBox(
        //   height: kToolbarHeight,
        //   child: Align(
        //     alignment: Alignment.centerLeft,
        //     child: LayoutBuilder(
        //       builder: (context, constraints) => Image.asset(
        //         'assets/branding/cine_connect_appbar_logo.png',
        //         width: constraints.maxWidth,
        //         height: 54,
        //         fit: BoxFit.contain,
        //         alignment: Alignment.centerLeft,
        //         filterQuality: FilterQuality.high,
        //         errorBuilder: (_, __, ___) => const Align(
        //           alignment: Alignment.centerLeft,
        //           child: Text(
        //             'CINE CONNECT',
        //             maxLines: 1,
        //             overflow: TextOverflow.ellipsis,
        //             style: TextStyle(
        //               color: Color(0xFFBB57FF),
        //               fontWeight: FontWeight.w900,
        //               fontSize: 18,
        //             ),
        //           ),
        //         ),
        //       ),
        //     ),
        //   ),
        // ),
        title: LayoutBuilder(
          builder: (context, constraints) {
            return Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: constraints.maxWidth * 0.55,
                height: 88,
                child: Image.asset(
                  'assets/branding/cine_connect_appbar_logo.png',
                  fit: BoxFit.contain,
                  // height: 148,
                  alignment: Alignment.centerLeft,
                  filterQuality: FilterQuality.high,
                ),
              ),
            );
          },
        ),
        actions: [
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: Supabase.instance.client
                .from('cc_collaboration_notifications')
                .stream(primaryKey: ['id'])
                .eq('recipient_id', Supabase.instance.client.auth.currentUser?.id ?? ''),
            builder: (context, snapshot) {
              final hasUnread = snapshot.hasData &&
                  snapshot.data!.any((row) => row['is_read'] != true);
              final notificationColor = hasUnread
                  ? const Color(0xFFFF3B30)
                  : foreground;
              return IconButton(
                tooltip: hasUnread ? 'Notifications (unread)' : 'Notifications',
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(Icons.notifications_none,
                        color: notificationColor, size: 26),
                    if (hasUnread)
                      Positioned(
                        right: -2,
                        top: -1,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF3B30),
                            shape: BoxShape.circle,
                            border: Border.all(color: surface, width: 1),
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: onNotifications,
              );
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'More options',
            icon: Icon(Icons.more_vert, color: foreground),
            color: runtime?.color('surface') ?? const Color(0xFF15121E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: runtime?.color('border') ?? const Color(0xFF2B223B)),
            ),
            onSelected: (value) {
              if (value == 'language') {
                onChangeLanguage?.call();
              } else if (value == 'my_subscriptions') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MySubscriptionsScreen(),
                  ),
                );
              } else if (value == 'my_collaborations') {
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CcMyCollaborations()));
              } else if (value == 'messages') {
                if (onOpenMessages != null) {
                  onOpenMessages?.call();
                } else {
                  final langCode = Localizations.localeOf(context).languageCode;
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (ctx) => Scaffold(
                        appBar: CineConnectAppHeader(
                          onBack: () => Navigator.of(ctx).pop(),
                        ),
                        body: FeaturePage(
                          title: 'Messages',
                          languageCode: langCode,
                        ),
                      ),
                    ),
                  );
                }
              } else if (value == 'account_settings') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AccountSettingsScreen(),
                  ),
                );
              } else if (value == 'app_details') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AppDetailsScreen(
                    onNotifications: onNotifications,
                    onChangeLanguage: onChangeLanguage,
                    onOpenMessages: onOpenMessages,
                    onSignOut: onSignOut,
                  ),
                  ),
                );
              } else if (value == 'report_content') {
                onReportContent?.call();
              } else if (value == 'block_user') {
                onBlockUser?.call();
              } else if (value == 'sign_out') {
                onSignOut?.call();
              }
            },
            itemBuilder: (context) => [
              if (onChangeLanguage != null)
                PopupMenuItem<String>(
                  value: 'language',
                  child: Row(children: [
                    Icon(Icons.language, color: muted, size: 20),
                    SizedBox(width: 10),
                    Text('Language', style: menuStyle(TextStyle(color: foreground))),
                  ]),
                ),
              PopupMenuItem<String>(
                value: 'my_subscriptions',
                child: Row(children: [
                  Icon(Icons.card_membership_outlined,
                      color: muted, size: 20),
                  SizedBox(width: 10),
                  Text('My Subscriptions',
                      style: menuStyle(TextStyle(color: foreground))),
                ]),
              ),
              PopupMenuItem<String>(
                value: 'my_collaborations',
                child: Row(children: [
                  Icon(Icons.groups_outlined, color: muted, size: 20),
                  const SizedBox(width: 10),
                  Text('My Collaborations', style: menuStyle(TextStyle(color: foreground))),
                  FutureBuilder<int>(future:ccUnreadCollaborationCount(),builder:(context,s)=>s.hasData&&s.data!>0?Padding(padding:const EdgeInsets.only(left:6),child:Text('${s.data}',style:const TextStyle(color:Color(0xFFCA9BF5),fontWeight:FontWeight.bold))):const SizedBox.shrink()),
                ]),
              ),
              PopupMenuItem<String>(
                value: 'messages',
                child: Row(children: [
                  Icon(Icons.chat_bubble_outline, color: muted, size: 20),
                  const SizedBox(width: 10),
                  Text('Messages', style: menuStyle(TextStyle(color: foreground))),
                ]),
              ),
              PopupMenuItem<String>(
                value: 'account_settings',
                child: Row(children: [
                  Icon(Icons.manage_accounts_outlined,
                      color: muted, size: 20),
                  SizedBox(width: 10),
                  Text('Account & Privacy',
                      style: menuStyle(TextStyle(color: foreground))),
                ]),
              ),
              PopupMenuItem<String>(
                value: 'app_details',
                child: Row(children: [
                  Icon(Icons.info_outline_rounded, color: muted, size: 20),
                  const SizedBox(width: 10),
                  Text('App Details', style: menuStyle(TextStyle(color: foreground))),
                ]),
              ),
              if (onReportContent != null)
                PopupMenuItem<String>(
                  value: 'report_content',
                  child: Row(children: [
                    Icon(Icons.flag_outlined, color: muted, size: 20),
                    SizedBox(width: 10),
                    Text('Report profile',
                        style: menuStyle(TextStyle(color: foreground))),
                  ]),
                ),
              if (onBlockUser != null)
                PopupMenuItem<String>(
                  value: 'block_user',
                  child: Row(children: [
                    Icon(Icons.block_outlined,
                        color: Colors.redAccent, size: 20),
                    SizedBox(width: 10),
                    Text('Block profile',
                        style: TextStyle(color: Colors.redAccent)),
                  ]),
                ),
              if (onSignOut != null) const PopupMenuDivider(height: 1),
              if (onSignOut != null)
                PopupMenuItem<String>(
                  value: 'sign_out',
                  child: Row(children: [
                    Icon(Icons.logout, color: Colors.redAccent, size: 20),
                    SizedBox(width: 10),
                    Text('Sign Out',
                        style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.bold)),
                  ]),
                ),
            ],
          ),
        ],
      );
  }
}
