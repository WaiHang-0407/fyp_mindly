import 'dart:io';
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'package:image_picker/image_picker.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import '../../controllers/chat_controller.dart';
import '../../models/chat_message.dart';
import '../../models/chat_session.dart';
import '../../widgets/gradient_background.dart';

class ChatAiPage extends StatefulWidget {
  final ChatSession session;
  final ChatController controller;
  final String animal;

  const ChatAiPage({
    super.key,
    required this.session,
    required this.controller,
    required this.animal,
  });

  @override
  State<ChatAiPage> createState() => _ChatAiPageState();
}

class _ChatAiPageState extends State<ChatAiPage> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();
  bool _showEmoji = false;
  bool _hasLoadedInitialMessages = false;

  String get _animalLabel {
    final animal = _animalKey(widget.animal);
    if (animal == 'guinea-pig') return 'Guinea Pig';
    return animal[0].toUpperCase() + animal.substring(1);
  }

  String get _animalAsset => 'assets/images/${_animalKey(widget.animal)}.png';

  String _animalKey(String animal) {
    return animal.trim().toLowerCase().replaceAll(' ', '-');
  }

  @override
  void initState() {
    super.initState();
    widget.controller.loadMessages(widget.session.id);
    widget.controller.addListener(_onUpdate);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onUpdate);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onUpdate() {
    setState(() {});

    final justFinishedInitialLoad =
        !_hasLoadedInitialMessages && !widget.controller.isLoading;
    if (!widget.controller.isLoading) {
      _hasLoadedInitialMessages = true;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      final target = _scrollController.position.maxScrollExtent;
      if (justFinishedInitialLoad) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send() {
    final text = _textController.text.trim();
    if (text.isEmpty || widget.controller.isSending) return;
    _textController.clear();
    setState(() => _showEmoji = false);
    widget.controller.sendMessage(
      widget.session.id,
      text,
      _animalKey(widget.animal),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(source: source, imageQuality: 70);
    if (picked == null) return;
    await widget.controller.sendImage(
      widget.session.id,
      File(picked.path),
      _animalKey(widget.animal),
    );
  }

  void _showImageOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.colors.dialogSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
 leading: Icon(Icons.camera_alt, color: context.colors.ink),
 title: Text(
                'Take a photo',
                style: TextStyle(color: context.colors.ink),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
 leading: Icon(Icons.photo_library, color: context.colors.ink),
 title: Text(
                'Choose from gallery',
                style: TextStyle(color: context.colors.ink),
              ),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GradientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Image.asset('assets/images/back.png', height: 24, width: 24),
            onPressed: () => Navigator.pop(context),
          ),
          title: Row(
            children: [
              Image.asset(_animalAsset, height: 36, width: 36),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Mindly $_animalLabel',
 style: TextStyle(
                      color: context.colors.ink,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
 Text(
                    'Always here for you',
                    style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54), fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            // Messages
            Expanded(
              child: widget.controller.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : widget.controller.messages.isEmpty
                  ? _buildEmptyState()
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: widget.controller.messages.length,
                      itemBuilder: (context, index) {
                        final msg = widget.controller.messages[index];
                        return _buildMessageBubble(
                          msg: msg,
                        ); // 👈 pass whole msg
                      },
                    ),
            ),

            // Typing indicator
            if (widget.controller.isSending)
              Padding(
                padding: const EdgeInsets.only(left: 16, bottom: 4),
                child: Row(
                  children: [
                    Image.asset(_animalAsset, height: 24, width: 24),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.ink.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '$_animalLabel is typing...',
 style: TextStyle(
                          color: context.colors.ink.withValues(alpha: 0.54),
                          fontStyle: FontStyle.italic,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Emoji picker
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

            // Input bar
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
              color: Colors.transparent,
              child: Row(
                children: [
                  // Emoji button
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

                  // Image button
                  IconButton(
 icon: Icon(
                      Icons.image_outlined,
                      color: context.colors.ink.withValues(alpha: 0.70),
                    ),
                    onPressed: _showImageOptions,
                  ),

                  // Text field
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: context.colors.ink.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: context.colors.ink.withOpacity(0.2),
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

                  // Send button
                  GestureDetector(
                    onTap: _send,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: widget.controller.isSending
                            ? context.colors.ink.withValues(alpha: 0.24)
                            : context.colors.ink,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.send_rounded,
                        color: widget.controller.isSending
                            ? context.colors.ink.withValues(alpha: 0.54)
                            : context.colors.inkInverse,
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

  // Replace _buildMessageBubble with this:
  Widget _buildMessageBubble({required ChatMessage msg}) {
    final isUser = msg.role == 'user';

    // Deleted message placeholder
    if (msg.isDeleted) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: context.colors.ink.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.colors.ink.withOpacity(0.1)),
              ),
 child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.block, color: context.colors.ink.withValues(alpha: 0.30), size: 14),
                  SizedBox(width: 6),
                  Text(
                    'Message deleted',
                    style: TextStyle(
                      color: context.colors.ink.withValues(alpha: 0.30),
                      fontStyle: FontStyle.italic,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            Image.asset(_animalAsset, height: 28, width: 28),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: GestureDetector(
              onLongPress: () => _showMessageOptions(msg), // 👈 long press
              child: Container(
                padding: msg.imageUrl != null
                    ? const EdgeInsets.all(4)
                    : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isUser
                      ? context.colors.ink.withOpacity(0.25)
                      : context.colors.ink.withOpacity(0.1),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isUser ? 16 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 16),
                  ),
                  border: Border.all(
                    color: isUser
                        ? context.colors.ink.withOpacity(0.3)
                        : context.colors.ink.withOpacity(0.1),
                  ),
                ),
                child: msg.imageUrl != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          msg.imageUrl!,
                          width: 200,
                          fit: BoxFit.cover,
                          loadingBuilder: (_, child, progress) =>
                              progress == null
                              ? child
                              : const SizedBox(
                                  width: 200,
                                  height: 150,
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                        ),
                      )
                    : Text(
                        msg.content,
 style: TextStyle(
                          color: context.colors.ink,
                          fontSize: 14,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Add this method to _ChatAiPageState:
  void _showMessageOptions(ChatMessage msg) {
    final isUser = msg.role == 'user';
    showModalBottomSheet(
      context: context,
      backgroundColor: context.colors.dialogSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 8, bottom: 4),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: context.colors.ink.withValues(alpha: 0.24),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            if (isUser)
              ListTile(
 leading: Icon(
                  Icons.delete_outline,
                  color: context.colors.danger,
                ),
 title: Text(
                  'Delete message',
                  style: TextStyle(color: context.colors.danger),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _confirmDelete(msg);
                },
              )
            else
              ListTile(
 leading: Icon(
                  Icons.visibility_off_outlined,
                  color: context.colors.ink.withValues(alpha: 0.70),
                ),
 title: Text(
                  'Hide this reply',
                  style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
                ),
 subtitle: Text(
                  'Only hidden from view, not deleted',
                  style: TextStyle(color: context.colors.ink.withValues(alpha: 0.38), fontSize: 12),
                ),
                onTap: () {
                  Navigator.pop(context);
                  widget.controller.hideMessage(msg.id);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(ChatMessage msg) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: context.colors.dialogSurface,
 title: Text(
          'Delete message?',
          style: TextStyle(color: context.colors.ink),
        ),
 content: Text(
          'This message will be marked as deleted.',
          style: TextStyle(color: context.colors.ink.withValues(alpha: 0.70)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
 child: Text(
              'Cancel',
              style: TextStyle(color: context.colors.ink.withValues(alpha: 0.54)),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              widget.controller.deleteMessage(msg.id);
            },
 child: Text(
              'Delete',
              style: TextStyle(color: context.colors.danger),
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
          Image.asset(_animalAsset, height: 80, width: 80),
          const SizedBox(height: 16),
          Text(
            "Hi! I'm your $_animalLabel",
 style: TextStyle(
              color: context.colors.ink,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "I'm here to listen and support you.\nFeel free to share anything.",
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.colors.ink.withOpacity(0.6),
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
