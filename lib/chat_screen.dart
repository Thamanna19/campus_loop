
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'chat_service.dart';
import 'payment_service.dart';
import 'payments_screen.dart' show payRequestWithFeedback;

const Color chatPrimary = Color(0xFF52796F);
const Color chatBackground = Color(0xFFFAF9F6);

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherUserName;
  final String listingTitle;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.otherUserName,
    required this.listingTitle,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController messageController =
      TextEditingController();

  final ChatService chatService = ChatService();

  final PaymentService paymentService = PaymentService();

  bool isSending = false;

  // Loaded from the chat + listing docs so we know who can request payment.
  bool isLender = false;
  String? listingId;
  String? borrowerId;
  String borrowerName = 'Student';
  int suggestedAmount = 0;

  @override
  void initState() {
    super.initState();
    _loadPaymentContext();
  }

  Future<void> _loadPaymentContext() async {
    try {
      final me = FirebaseAuth.instance.currentUser!.uid;
      final db = FirebaseFirestore.instance;
      final chat = (await db.collection('chats').doc(widget.chatId).get()).data();
      if (chat == null) return;

      final lid = chat['listingId'] as String?;
      final participants = List<String>.from(chat['participants'] ?? const []);
      if (lid == null || participants.length != 2) return;

      final listing = (await db.collection('listings').doc(lid).get()).data();
      if (listing == null) return;

      final ownerId = listing['ownerId'] as String?;
      final other = participants.firstWhere((p) => p != me, orElse: () => '');
      // For "Requests" listings the owner is the one asking, so the
      // responder is the lender; otherwise the owner lends.
      final lenderId = listing['type'] == 'Requests' ? other : ownerId;

      final names = Map<String, dynamic>.from(chat['participantNames'] ?? {});
      final priceMatch = RegExp(r'₹\s*(\d+)').firstMatch('${listing['price']}');

      if (!mounted) return;
      setState(() {
        listingId = lid;
        isLender = lenderId == me;
        borrowerId = isLender ? other : null;
        borrowerName = '${names[other] ?? 'Student'}';
        suggestedAmount = int.tryParse(priceMatch?.group(1) ?? '') ?? 0;
      });
    } catch (_) {
      // Payment request button just stays hidden.
    }
  }

  Future<void> requestPayment() async {
    final controller = TextEditingController(
      text: suggestedAmount > 0 ? '$suggestedAmount' : '',
    );
    final messenger = ScaffoldMessenger.of(context);

    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Request payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$borrowerName will see a Pay button for exactly this amount.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount',
                prefixText: '₹ ',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final v = int.tryParse(controller.text.trim());
              if (v == null || v < 1 || v > 50000) return;
              Navigator.pop(dialogContext, v);
            },
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (amount == null || listingId == null || borrowerId == null) return;

    try {
      await paymentService.createRequest(
        chatId: widget.chatId,
        listingId: listingId!,
        listingTitle: widget.listingTitle,
        borrowerId: borrowerId!,
        borrowerName: borrowerName,
        amountRupees: amount,
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not send request: $e')),
      );
    }
  }

  Future<void> sendMessage() async {
    final message = messageController.text.trim();

    if (message.isEmpty || isSending) return;

    setState(() {
      isSending = true;
    });

    messageController.clear();

    try {
      await chatService.sendMessage(
        chatId: widget.chatId,
        message: message,
      );
    } catch (e) {
      if (!mounted) return;

      messageController.text = message;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send message: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSending = false;
        });
      }
    }
  }

  @override
  void dispose() {
    messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId =
        FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: chatBackground,
      appBar: AppBar(
        backgroundColor: chatBackground,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.otherUserName,
              style: const TextStyle(
                color: Color(0xFF252A28),
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              widget.listingTitle,
              style: const TextStyle(
                color: Color(0xFF858B86),
                fontSize: 12,
              ),
            ),
          ],
        ),
        actions: [
          if (isLender)
            TextButton.icon(
              onPressed: requestPayment,
              icon: const Icon(Icons.payments_outlined, size: 18),
              label: const Text('Request payment'),
              style: TextButton.styleFrom(foregroundColor: chatPrimary),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<
                QuerySnapshot<Map<String, dynamic>>>(
              stream: chatService.getMessages(widget.chatId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Unable to load messages.'),
                  );
                }

                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: chatPrimary,
                    ),
                  );
                }

                final messages = snapshot.data?.docs ?? [];

                if (messages.isEmpty) {
                  return const Center(
                    child: Text(
                      'No messages yet.\nSay hello!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF858B86),
                        height: 1.6,
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message =
                        messages[messages.length - 1 - index]
                            .data();

                    final isMe =
                        message['senderId'] == currentUserId;

                    if (message['type'] == 'payment_request' &&
                        message['requestId'] != null) {
                      return _PaymentRequestCard(
                        requestId: message['requestId'] as String,
                        isMe: isMe,
                        service: paymentService,
                      );
                    }

                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(
                          maxWidth:
                              MediaQuery.of(context).size.width *
                                  0.75,
                        ),
                        margin:
                            const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: isMe
                              ? chatPrimary
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          message['text'] ?? '',
                          style: TextStyle(
                            color: isMe
                                ? Colors.white
                                : const Color(0xFF252A28),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(
                  color: Color(0xFFE9EDE9),
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: messageController,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization:
                        TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Write a message...',
                      filled: true,
                      fillColor: chatBackground,
                      contentPadding:
                          const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: (_) => sendMessage(),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  onPressed: isSending ? null : sendMessage,
                  style: IconButton.styleFrom(
                    backgroundColor: chatPrimary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


// A payment request shown inline in the chat. Reads the live request so the
// status flips to "Paid" for both people as soon as the borrower pays.
class _PaymentRequestCard extends StatefulWidget {
  final String requestId;
  final bool isMe; // true = I'm the lender who sent it
  final PaymentService service;

  const _PaymentRequestCard({
    required this.requestId,
    required this.isMe,
    required this.service,
  });

  @override
  State<_PaymentRequestCard> createState() => _PaymentRequestCardState();
}

class _PaymentRequestCardState extends State<_PaymentRequestCard> {
  bool busy = false;

  Future<void> _pay() async {
    setState(() => busy = true);
    await payRequestWithFeedback(context, widget.requestId);
    if (mounted) setState(() => busy = false);
  }

  Future<void> _cancel() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.service.cancelRequest(widget.requestId);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not cancel: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: widget.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        width: MediaQuery.of(context).size.width * 0.75,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: chatPrimary.withValues(alpha: 0.35)),
        ),
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: widget.service.watchRequest(widget.requestId),
          builder: (context, snap) {
            final data = snap.data?.data();
            if (data == null) {
              return const Text('Payment request',
                  style: TextStyle(color: Color(0xFF858B86)));
            }
            final status = '${data['status']}';
            final amount = '₹${data['amount']}';

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.payments_outlined,
                        size: 18, color: chatPrimary),
                    const SizedBox(width: 8),
                    Text(
                      widget.isMe ? 'You requested' : 'Payment requested',
                      style: const TextStyle(
                          color: Color(0xFF858B86), fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  amount,
                  style: const TextStyle(
                    color: Color(0xFF252A28),
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${data['listingTitle'] ?? ''}',
                  style: const TextStyle(
                      color: Color(0xFF858B86), fontSize: 12),
                ),
                const SizedBox(height: 12),
                if (status == 'paid')
                  const Row(children: [
                    Icon(Icons.check_circle, color: chatPrimary, size: 18),
                    SizedBox(width: 6),
                    Text('Paid',
                        style: TextStyle(
                            color: chatPrimary, fontWeight: FontWeight.bold)),
                  ])
                else if (status == 'cancelled')
                  const Text('Cancelled',
                      style: TextStyle(color: Color(0xFF858B86)))
                else if (widget.isMe)
                  Row(children: [
                    const Text('Waiting for payment',
                        style: TextStyle(color: Color(0xFF858B86))),
                    const Spacer(),
                    TextButton(onPressed: _cancel, child: const Text('Cancel')),
                  ])
                else
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: busy ? null : _pay,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: chatPrimary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : Text('Pay $amount'),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
