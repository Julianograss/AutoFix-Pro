import 'package:flutter/material.dart';

import '../data/app_store.dart';

class OrderChatDialog extends StatefulWidget {
  const OrderChatDialog({
    super.key,
    required this.store,
    required this.orderId,
    required this.senderName,
    required this.senderRole,
  });

  final AppStore store;
  final String orderId;
  final String senderName;
  final String senderRole;

  @override
  State<OrderChatDialog> createState() => _OrderChatDialogState();
}

class _OrderChatDialogState extends State<OrderChatDialog> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  Future<void> _send() async {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;
    try {
      await widget.store.sendMessage(
        orderId: widget.orderId,
        senderName: widget.senderName,
        senderRole: widget.senderRole,
        message: message,
      );
    } on StateError catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
      return;
    }
    if (!mounted) return;
    _messageController.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(_scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(children: [Icon(Icons.forum_outlined), SizedBox(width: 10), Expanded(child: Text('Chat da ordem de serviço'))]),
      content: SizedBox(
        width: 520,
        height: 440,
        child: AnimatedBuilder(
          animation: widget.store,
          builder: (context, _) {
            final messages = widget.store.messagesForOrder(widget.orderId);
            return Column(children: [
              Expanded(
                child: messages.isEmpty
                    ? const Center(child: Text('Nenhuma mensagem ainda.'))
                    : ListView.builder(
                        controller: _scrollController,
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final item = messages[index];
                          final mine = item.senderRole == widget.senderRole;
                          return Align(
                            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 390),
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: mine ? Theme.of(context).colorScheme.primaryContainer : Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(item.senderName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                                const SizedBox(height: 4),
                                Text(item.message),
                                const SizedBox(height: 5),
                                Text(_timeLabel(item.sentAt), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                              ]),
                            ),
                          );
                        },
                      ),
              ),
              const Divider(height: 20),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(hintText: 'Escreva uma mensagem...', border: OutlineInputBorder(), isDense: true),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(onPressed: _send, tooltip: 'Enviar mensagem', icon: const Icon(Icons.send)),
              ]),
            ]);
          },
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
    );
  }
}

String _timeLabel(DateTime date) => '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
