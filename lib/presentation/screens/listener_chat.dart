import 'dart:async';

import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../controllers/listener_controller.dart';
import '../../../models/listener.dart';
import '../../../models/listener_message.dart';
import '../../../widgets/gradient_background.dart';
import '../../../widgets/report_dialog.dart';

class ListenerChatPage extends StatefulWidget {
  final ListenerModel listener;
  final String conversationId;
  final bool isListenerSide;
  final bool readOnly;
  final String? readOnlyMessage;

  const ListenerChatPage({
    super.key,
    required this.listener,
    required this.conversationId,
    this.isListenerSide = false,
    this.readOnly = false,
    this.readOnlyMessage,
  });

  @override
  State<ListenerChatPage> createState() => _ListenerChatPageState();
}

class _ListenerChatPageState extends State<ListenerChatPage> {
  final ListenerController _controller = ListenerController();
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final supabase = Supabase.instance.client;
  RealtimeChannel? _messageChannel;
  RealtimeChannel? _conversationChannel;

  bool _isLoading = true;
  bool _isSending = false;
  bool _showEmoji = false;
  bool _isClosed = false;
  bool _reviewPrompted = false;

  List<ListenerMessageModel> _messages = [];

  @override
  void initState() {
    super.initState();
    _loadMessages(initial: true);
    _loadConversationStatus();
    _listenToMessages();
    _listenToConversationUpdates();
  }

  @override
  void dispose() {
    _messageChannel?.unsubscribe();
    _conversationChannel?.unsubscribe();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _listenToMessages() {
    _messageChannel = supabase
        .channel('listener_chat_${widget.conversationId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'listener_message',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: widget.conversationId,
          ),
          callback: (payload) {
            _handleRealtimeMessage(payload);
          },
        )
        .subscribe();
  }

  void _handleRealtimeMessage(PostgresChangePayload payload) {
    final record = payload.newRecord;
    if (record.isEmpty) {
      _loadMessages();
      return;
    }

    final message = ListenerMessageModel.fromMap(record);

    if (!mounted) return;

    setState(() {
      _messages.removeWhere((existing) {
        final isSameSavedMessage = existing.id == message.id;
        final isMatchingLocalMessage =
            existing.id.startsWith('local_') &&
            existing.senderType == message.senderType &&
            existing.message == message.message;
        return isSameSavedMessage || isMatchingLocalMessage;
      });
      _messages.add(message);
      _messages.sort((a, b) {
        final left = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final right = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return left.compareTo(right);
      });
      _isLoading = false;
    });

    _scrollToBottom();
  }

  void _listenToConversationUpdates() {
    _conversationChannel = supabase
        .channel('listener_conversation_${widget.conversationId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'listener_conversation',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.conversationId,
          ),
          callback: (_) async {
            await _handleConversationUpdate();
          },
        )
        .subscribe();
  }

  Future<void> _handleConversationUpdate() async {
    final status = await _controller.getConversationStatus(
      widget.conversationId,
    );

    if (!mounted) return;
    if (status != 'closed' || _reviewPrompted) return;

    setState(() {
      _isClosed = true;
      _reviewPrompted = true;
      _showEmoji = false;
    });

    if (widget.isListenerSide) {
      if (!widget.readOnly && mounted) {
        Navigator.pop(context, true);
      }
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: context.colors.dialogSurface,
 title: Text(
            'Session ended',
            style: TextStyle(color: context.colors.ink),
          ),
          content: Text(
            '${widget.listener.name} has ended the listener session.',
 style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70), height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
 child: Text('OK', style: TextStyle(color: context.colors.ink)),
            ),
          ],
        );
      },
    );

    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _showRatingPopup();

    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  Future<void> _loadMessages({bool initial = false}) async {
    final messages = await _controller.getMessages(widget.conversationId);

    if (!mounted) return;

    setState(() {
      _messages = messages;
      _isLoading = false;
    });

    _scrollToBottom(animate: !initial);
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      final target = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    });
  }

  Future<void> _send() async {
    final text = _textController.text.trim();

    if (text.isEmpty || _isSending) return;

    final senderType = widget.isListenerSide ? 'listener' : 'patient';
    final localMessage = ListenerMessageModel(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      conversationId: widget.conversationId,
      senderType: senderType,
      message: text,
      createdAt: DateTime.now(),
    );

    setState(() {
      _isSending = true;
      _showEmoji = false;
      _messages.add(localMessage);
      _isLoading = false;
    });

    _textController.clear();
    _scrollToBottom();

    final error = await _controller.sendMessage(
      conversationId: widget.conversationId,
      message: text,
      senderType: senderType,
    );

    if (!mounted) return;

    setState(() {
      _isSending = false;
    });

    if (error != null) {
      setState(() {
        _messages.removeWhere((message) => message.id == localMessage.id);
      });
      _textController.text = text;
      _textController.selection = TextSelection.fromPosition(
        TextPosition(offset: _textController.text.length),
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    await _loadMessages();
  }

  Future<void> _confirmEndSession() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.dialogSurface,
 title: Text(
          'End session?',
          style: TextStyle(color: context.colors.ink),
        ),
 content: Text(
          'This will close the listener session. The patient will need to request a new session next time.',
          style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
 child: Text(
              'Cancel',
              style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
 child: Text('End', style: TextStyle(color: context.colors.danger)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    if (!widget.isListenerSide) {
      setState(() => _reviewPrompted = true);
    }

    final error = await _controller.endSession(widget.conversationId);

    if (!mounted) return;

    if (error != null) {
      if (!widget.isListenerSide) {
        setState(() => _reviewPrompted = false);
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    if (!widget.isListenerSide) {
      await _showRatingPopup();
    }

    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) {
      setState(() {
        _isClosed = true;
        _reviewPrompted = true;
      });
      Navigator.pop(context, true);
    }
  }

  Future<void> _reportMessage(ListenerMessageModel msg) async {
    final reason = await showReportReasonDialog(
      context,
      title: 'Report this message',
      reasons: const [
        'Harassment',
        'Inappropriate content',
        'Spam',
        'Other',
      ],
    );
    if (reason == null) return;

    final reported = await _controller.reportMessage(msg.id, reason);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(reported ? 'Report submitted' : 'Unable to submit report'),
      ),
    );
  }

  Future<void> _reportListener() async {
    final listenerUserId = widget.listener.userId;
    if (listenerUserId == null) return;

    final reason = await showReportReasonDialog(
      context,
      title: 'Report ${widget.listener.name}',
      reasons: const [
        'Harassment',
        'Inappropriate content',
        'Unprofessional conduct',
        'Other',
      ],
    );
    if (reason == null) return;

    final reported = await _controller.reportListener(listenerUserId, reason);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(reported ? 'Report submitted' : 'Unable to submit report'),
      ),
    );
  }

  Future<void> _showChatMenu() async {
    final action = await showModalBottomSheet<VoidCallback>(
      context: context,
      backgroundColor: context.colors.dialogSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_isClosed && !widget.readOnly)
              ListTile(
                leading: Icon(Icons.call_end, color: context.colors.danger),
                title: Text(
                  'End Session',
                  style: TextStyle(color: context.colors.danger),
                ),
                onTap: () => Navigator.pop(context, _confirmEndSession),
              ),
            if (!widget.isListenerSide && widget.listener.userId != null)
              ListTile(
                leading: Icon(
                  Icons.flag_outlined,
                  color: context.colors.ink.withValues(alpha: 0.70),
                ),
                title: Text(
                  'Report Listener',
                  style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                ),
                onTap: () => Navigator.pop(context, _reportListener),
              ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    action?.call();
  }

  Future<void> _loadConversationStatus() async {
    final status = await _controller.getConversationStatus(
      widget.conversationId,
    );

    if (!mounted) return;

    setState(() {
      _isClosed = status == 'closed';
    });
  }

  Widget _buildMessageBubble(ListenerMessageModel msg) {
    final isMine = widget.isListenerSide
        ? msg.senderType == 'listener'
        : msg.senderType == 'patient';

    final oppositeAvatarText = widget.isListenerSide
        ? 'P'
        : widget.listener.name.isNotEmpty
        ? widget.listener.name[0].toUpperCase()
        : '?';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMine) ...[
            CircleAvatar(
              radius: 14,
              backgroundColor: context.colors.ink.withValues(alpha: 0.18),
              child: Text(
                oppositeAvatarText,
 style: TextStyle(
                  color: context.colors.ink,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: GestureDetector(
              onLongPress: (!isMine && !widget.isListenerSide)
                  ? () => _reportMessage(msg)
                  : null,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isMine
                      ? context.colors.ink.withValues(alpha: 0.25)
                      : context.colors.ink.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isMine ? 16 : 4),
                    bottomRight: Radius.circular(isMine ? 4 : 16),
                  ),
                  border: Border.all(
                    color: isMine
                        ? context.colors.ink.withValues(alpha: 0.3)
                        : context.colors.ink.withValues(alpha: 0.1),
                  ),
                ),
                child: Text(
                  msg.message,
 style: TextStyle(
                    color: context.colors.ink,
                    fontSize: 14,
                    height: 1.35,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🎧', style: TextStyle(fontSize: 72)),
          const SizedBox(height: 16),
          Text(
            widget.isListenerSide
                ? 'You accepted this request'
                : 'You are now connected with ${widget.listener.name}',
            textAlign: TextAlign.center,
 style: TextStyle(
              color: context.colors.ink,
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.isListenerSide
                ? 'Start the conversation when you are ready.'
                : 'Feel free to share what is on your mind.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.ink.withValues(alpha: 0.6),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titleText = widget.isListenerSide
        ? 'Patient Chat'
        : widget.listener.name;

    final avatarText = widget.isListenerSide
        ? 'P'
        : widget.listener.name.isNotEmpty
        ? widget.listener.name[0].toUpperCase()
        : '?';

    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Image.asset(
              'assets/images/back.png',
              height: 24,
              width: 24,
            ),
            onPressed: () => Navigator.pop(context),
          ),
            title: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: context.colors.ink.withValues(alpha: 0.18),
                  child: Text(
                    avatarText,
 style: TextStyle(
                      color: context.colors.ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titleText,
 style: TextStyle(
                        color: context.colors.ink,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
 Text(
                      'Active listener session',
                      style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54), fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              if ((!_isClosed && !widget.readOnly) ||
                  (!widget.isListenerSide && widget.listener.userId != null))
                IconButton(
 icon: Icon(Icons.more_vert, color: context.colors.ink),
                  onPressed: _showChatMenu,
                ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _messages.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          return _buildMessageBubble(_messages[index]);
                        },
                      ),
              ),

              if (_showEmoji)
                SizedBox(
                  height: 280,
                  child: EmojiPicker(
                    onEmojiSelected: (_, emoji) {
                      _textController.text += emoji.emoji;
                      _textController.selection = TextSelection.fromPosition(
                        TextPosition(offset: _textController.text.length),
                      );
                    },
                    config: Config(
                      height: 280,
 emojiViewConfig: EmojiViewConfig(
                        backgroundColor: context.colors.dialogSurface,
                      ),
 categoryViewConfig: CategoryViewConfig(
                        backgroundColor: context.colors.dialogSurface,
                        iconColor: context.colors.ink.withValues(alpha: 0.54),
                        iconColorSelected: context.colors.ink,
                        indicatorColor: context.colors.ink,
                      ),
                    ),
                  ),
                ),
              if (_isClosed || widget.readOnly)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Text(
                    widget.readOnlyMessage ?? 'This session has ended.',
                    textAlign: TextAlign.center,
 style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54)),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                  color: Colors.transparent,
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          _showEmoji
                              ? Icons.keyboard
                              : Icons.emoji_emotions_outlined,
                          color: context.colors.ink.withValues(alpha: 0.70),
                        ),
                        onPressed: () {
                          setState(() => _showEmoji = !_showEmoji);
                          if (_showEmoji) FocusScope.of(context).unfocus();
                        },
                      ),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.colors.ink.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: context.colors.ink.withValues(alpha: 0.2),
                            ),
                          ),
                          child: TextField(
                            controller: _textController,
 style: TextStyle(color: context.colors.ink),
                            maxLines: null,
                            textCapitalization: TextCapitalization.sentences,
                            onTap: () => setState(() => _showEmoji = false),
 decoration: InputDecoration(
                              hintText: 'Type a message...',
                              hintStyle: TextStyle(color: context.colors.ink.withValues(alpha: 0.38)),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            onSubmitted: (_) => _send(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _send,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: _isSending ? context.colors.ink.withValues(alpha: 0.24) : context.colors.ink,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.send_rounded,
                            color: _isSending ? context.colors.ink.withValues(alpha: 0.54) : context.colors.inkInverse,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
  }



  Future<bool> _showRatingPopup() async {
    int selectedRating = 0;
    final remarkController = TextEditingController();

    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: context.colors.dialogSurface,
            title: Row(
              children: [
 Expanded(
                  child: Text(
                    'Rate your listener',
                    style: TextStyle(color: context.colors.ink),
                  ),
                ),
                IconButton(
 icon: Icon(Icons.close, color: context.colors.ink.withValues(alpha: 0.54)),
                  onPressed: () => Navigator.pop(context, false),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final starNumber = index + 1;
                    return IconButton(
                      onPressed: () {
                        setDialogState(() {
                          selectedRating = starNumber;
                        });
                      },
                      icon: Icon(
                        selectedRating >= starNumber
                            ? Icons.star
                            : Icons.star_border,
                        color: Colors.amber,
                        size: 34,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: remarkController,
 style: TextStyle(color: context.colors.ink),
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'Optional remark...',
 hintStyle: TextStyle(color: context.colors.ink.withValues(alpha: 0.38)),
                    filled: true,
                    fillColor: context.colors.ink.withValues(alpha: 0.08),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: selectedRating == 0
                    ? null
                    : () async {
                        final error = await _controller.submitSessionRating(
                          conversationId: widget.conversationId,
                          rating: selectedRating,
                          remark: remarkController.text,
                        );

                        if (!context.mounted) return;

                        if (error != null) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(error)));
                          return;
                        }

                        Navigator.pop(context, true);
                      },
 child: Text(
                  'Submit',
                  style: TextStyle(color: context.colors.ink),
                ),
              ),
            ],
          );
        },
      ),
    );

    remarkController.dispose();
    return submitted ?? false;
  }
}
