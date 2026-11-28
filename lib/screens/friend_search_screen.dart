import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/firestore_user.dart';
import '../services/firestore_user_service.dart';
import '../services/friends_service.dart';
import '../utils/error_handler.dart';
import 'friend_profile_screen.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ui_kit.dart';
import '../widgets/user_avatar.dart';

class FriendSearchScreen extends StatefulWidget {
  static const routeName = '/friend-search';
  const FriendSearchScreen({super.key});

  @override
  State<FriendSearchScreen> createState() => _FriendSearchScreenState();
}

class _FriendSearchScreenState extends State<FriendSearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<FirestoreUser> _results = [];
  bool _loading = false;
  String? _error;
  // Created on first use, so opening the screen needs no Firebase.
  late final FriendsService _friendsService = FriendsService();

  Future<void> _searchUsers(String query) async {
    setState(() {
      _loading = true;
      _error = null;
      _results = [];
    });
    try {
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      final users = await FirestoreUserService.searchUsers(query);

      // Filter out current user from results
      final filteredUsers = users
          .where((user) => user.uid != currentUserId)
          .toList();

      if (!mounted) return;
      setState(() {
        _results = filteredUsers;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ErrorHandler.getUserMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _sendFriendRequest(String targetUid) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await _friendsService.sendFriendRequest(user.uid, targetUid);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Friend request sent!')));
    } catch (e) {
      if (!mounted) return;
      ErrorHandler.showErrorSnackBar(context, ErrorHandler.getUserMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final searched = _searchController.text.trim().isNotEmpty;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
        child: AppCard(
          color: AppPalette.peach,
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, color: AppPalette.ink),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Text(
                  _error!,
                  style: AppText.body(14, color: AppPalette.ink),
                ),
              ),
            ],
          ),
        ),
      );
    } else if (_results.isNotEmpty) {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.page,
          0,
          AppSpace.page,
          AppSpace.xxl,
        ),
        itemCount: _results.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
        itemBuilder: (context, index) {
          final user = _results[index];
          return AppCard(
            padding: const EdgeInsets.all(AppSpace.md),
            onTap: () => _openFriendProfile(user),
            child: Row(
              children: [
                UserAvatar(
                  radius: 24,
                  name: user.displayName,
                  photoUrl: user.photoURL,
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(
                    user.displayName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(
                      16,
                      color: p.text,
                      weight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                RoundIconButton(
                  icon: Icons.person_add_alt_1_rounded,
                  tooltip: 'Add friend',
                  background: AppPalette.lime,
                  foreground: AppPalette.ink,
                  size: 44,
                  onTap: () => _sendFriendRequest(user.uid),
                ),
              ],
            ),
          );
        },
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.all(AppSpace.page),
        children: [
          const SizedBox(height: AppSpace.xl),
          Icon(
            searched ? Icons.person_search_rounded : Icons.group_add_rounded,
            size: 56,
            color: p.textMuted,
          ),
          const SizedBox(height: AppSpace.md),
          Text(
            searched ? 'No one found' : 'Find people you walk with',
            textAlign: TextAlign.center,
            textScaler: AppText.headlineScaler(context),
            style: AppText.display(24, color: p.text),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            searched
                ? 'Check the spelling, or try their first name only.'
                : 'Search by name, then send a friend request.',
            textAlign: TextAlign.center,
            style: AppText.body(15, color: p.textMuted),
          ),
        ],
      );
    }

    return AppPage(
      title: 'Find friends',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.page,
              AppSpace.sm,
              AppSpace.page,
              AppSpace.lg,
            ),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              textCapitalization: TextCapitalization.words,
              style: AppText.body(16, color: p.text),
              decoration: InputDecoration(
                hintText: 'Search by name',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.arrow_forward_rounded),
                  onPressed: () => _searchUsers(_searchController.text.trim()),
                ),
              ),
              onSubmitted: (value) => _searchUsers(value.trim()),
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }

  void _openFriendProfile(FirestoreUser user) {
    Navigator.of(context).pushNamed(
      FriendProfileScreen.routeName,
      arguments: FriendProfileScreenArgs(
        userId: user.uid,
        displayName: user.displayName,
        photoUrl: user.photoURL,
      ),
    );
  }
}
