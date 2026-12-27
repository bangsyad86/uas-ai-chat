import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/chat_provider.dart';
import '../widgets/chat_view.dart';
import '../widgets/session_list_panel.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const double _desktopBreakpoint = 800;
  bool _sidebarOpen = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ChatProvider>().loadSessions();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final title = chat.activeSession?.title ?? 'UAS AI Chat';

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= _desktopBreakpoint;

        if (isDesktop) {
          return Scaffold(
            body: Row(
              children: [
                if (_sidebarOpen) ...[
                  const SizedBox(
                    width: 280,
                    child: SessionListPanel(isInDrawer: false),
                  ),
                  const VerticalDivider(width: 1),
                ],
                Expanded(
                  child: Column(
                    children: [
                      AppBar(
                        leading: IconButton(
                          tooltip: _sidebarOpen ? 'Tutup Sidebar' : 'Buka Sidebar',
                          onPressed: () =>
                              setState(() => _sidebarOpen = !_sidebarOpen),
                          icon: Icon(
                            _sidebarOpen ? Icons.menu_open : Icons.menu,
                          ),
                        ),
                        title: Text(title, overflow: TextOverflow.ellipsis),
                        actions: [
                          IconButton(
                            tooltip: 'Sesi Baru',
                            onPressed: () => context.read<ChatProvider>().createSession(),
                            icon: const Icon(Icons.add_comment_outlined),
                          ),
                          const SizedBox(width: 8),
                        ],
                      ),
                      const Divider(height: 1),
                      const Expanded(child: ChatView()),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // Layout mobile: Drawer untuk daftar sesi.
        return Scaffold(
          appBar: AppBar(
            title: Text(title, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'Sesi Baru',
                onPressed: () => context.read<ChatProvider>().createSession(),
                icon: const Icon(Icons.add_comment_outlined),
              ),
            ],
          ),
          drawer: const Drawer(
            child: SessionListPanel(isInDrawer: true),
          ),
          body: const ChatView(),
        );
      },
    );
  }
}
