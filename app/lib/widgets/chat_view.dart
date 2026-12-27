import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/chat_provider.dart';
import 'message_bubble.dart';

class ChatView extends StatefulWidget {
  const ChatView({super.key});

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  int _lastMessageCount = 0;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    await context.read<ChatProvider>().sendMessage(text);
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final colorScheme = Theme.of(context).colorScheme;

    if (chat.messages.length != _lastMessageCount || chat.isStreaming) {
      _lastMessageCount = chat.messages.length;
      _scrollToBottom();
    }

    return Column(
      children: [
        Expanded(
          child: chat.isLoadingMessages
              ? const Center(child: CircularProgressIndicator())
              : chat.messages.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              size: 48,
                              color: colorScheme.primary.withValues(alpha: 0.8),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Ada yang bisa saya bantu?',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tanyakan apa saja. Riwayat percakapan disimpan aman di server.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      itemCount: chat.messages.length,
                      itemBuilder: (context, index) {
                        final msg = chat.messages[index];
                        return Align(
                          alignment: msg.isUser
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 760),
                            child: MessageBubble(
                              message: msg,
                              onRetry: msg.isError && chat.failedPrompt != null
                                  ? chat.retryLastMessage
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
        ),
        // Banner error dengan tombol Coba Lagi
        if (!chat.isStreaming && chat.errorMessage != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: colorScheme.errorContainer,
            child: Row(
              children: [
                Icon(Icons.error_outline, size: 18, color: colorScheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    chat.errorMessage!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ),
                if (chat.failedPrompt != null)
                  TextButton.icon(
                    onPressed: chat.retryLastMessage,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Coba Lagi'),
                  ),
              ],
            ),
          ),
        // Input composer
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Pilihan level thinking (reasoning_effort)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Icon(
                            Icons.psychology_outlined,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          Text(
                            'Thinking:',
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          for (final option in const [
                            ('low', 'Cepat'),
                            ('medium', 'Seimbang'),
                            ('high', 'Mendalam'),
                          ])
                            ChoiceChip(
                              label: Text(
                                option.$2,
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: chat.reasoningEffort == option.$1,
                              onSelected: chat.isStreaming
                                  ? null
                                  : (_) => chat.setReasoningEffort(option.$1),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                        ],
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Focus(
                            onKeyEvent: (node, event) {
                              if (event is KeyDownEvent &&
                                  event.logicalKey == LogicalKeyboardKey.enter &&
                                  !HardwareKeyboard.instance.isShiftPressed) {
                                if (!chat.isStreaming) _send();
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: TextField(
                              controller: _inputCtrl,
                              minLines: 1,
                              maxLines: 5,
                              textInputAction: TextInputAction.newline,
                              decoration: const InputDecoration(
                                hintText: 'Tulis pertanyaanmu di sini...',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        chat.isStreaming
                            ? IconButton.filledTonal(
                                tooltip: 'Hentikan',
                                onPressed: chat.stopStreaming,
                                icon: const Icon(Icons.stop),
                              )
                            : IconButton.filled(
                                tooltip: 'Kirim',
                                onPressed: _send,
                                icon: const Icon(Icons.send),
                              ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
