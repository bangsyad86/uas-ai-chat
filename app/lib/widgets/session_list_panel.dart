import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/chat_session.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../screens/settings_dialog.dart';

class SessionListPanel extends StatelessWidget {
  final bool isInDrawer;

  const SessionListPanel({super.key, required this.isInDrawer});

  Future<void> _renameDialog(BuildContext context, ChatSession session) async {
    final controller = TextEditingController(text: session.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ganti Judul Sesi'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Judul baru'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (newTitle != null && newTitle.trim().isNotEmpty && context.mounted) {
      await context.read<ChatProvider>().renameSession(session.id, newTitle);
    }
  }

  Future<void> _confirmDelete(BuildContext context, ChatSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Sesi?'),
        content: Text('Percakapan "${session.title}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<ChatProvider>().deleteSession(session.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final chat = context.watch<ChatProvider>();
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: ColoredBox(
        color: colorScheme.surfaceContainerLow,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        await chat.createSession();
                        if (isInDrawer && context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Percakapan Baru'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: chat.isLoadingSessions && chat.sessions.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : chat.sessions.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              'Belum ada sesi percakapan.\nMulai chat baru di atas!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: colorScheme.onSurfaceVariant,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: chat.loadSessions,
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            itemCount: chat.sessions.length,
                            itemBuilder: (context, index) {
                              final session = chat.sessions[index];
                              final selected = chat.activeSession?.id == session.id;

                              return Card(
                                elevation: 0,
                                margin: const EdgeInsets.symmetric(vertical: 2),
                                color: selected
                                    ? colorScheme.primaryContainer.withValues(alpha: 0.7)
                                    : Colors.transparent,
                                child: ListTile(
                                  dense: true,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  leading: Icon(
                                    Icons.chat_bubble_outline,
                                    size: 18,
                                    color: selected
                                        ? colorScheme.onPrimaryContainer
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                  title: Text(
                                    session.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight:
                                          selected ? FontWeight.w600 : FontWeight.normal,
                                    ),
                                  ),
                                  onTap: () async {
                                    await chat.openSession(session.id);
                                    if (isInDrawer && context.mounted) {
                                      Navigator.of(context).pop();
                                    }
                                  },
                                  trailing: PopupMenuButton<String>(
                                    icon: const Icon(Icons.more_vert, size: 18),
                                    onSelected: (value) {
                                      if (value == 'rename') {
                                        _renameDialog(context, session);
                                      } else if (value == 'delete') {
                                        _confirmDelete(context, session);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'rename',
                                        child: Text('Ganti Judul'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Hapus'),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    child: Text(
                      (auth.user?.name.isNotEmpty ?? false)
                          ? auth.user!.name[0].toUpperCase()
                          : '?',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          auth.user?.name ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          auth.user?.email ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Pengaturan Backend',
                    onPressed: () => SettingsDialog.show(context),
                    icon: const Icon(Icons.settings_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Keluar',
                    onPressed: () {
                      context.read<ChatProvider>().reset();
                      context.read<AuthProvider>().logout();
                    },
                    icon: const Icon(Icons.logout, size: 20),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
