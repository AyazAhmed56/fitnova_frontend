import '../theme/app_background.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import '../utils/plain_text.dart';
import 'ai_coach_service.dart';

class AiCoachScreen extends StatefulWidget {
  const AiCoachScreen({super.key});

  @override
  State<AiCoachScreen> createState() => _AiCoachScreenState();
}

class _AiCoachScreenState extends State<AiCoachScreen> {
  // ============================================================
  // CONTROLLERS
  // ============================================================

  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final AiCoachService _aiCoachService = AiCoachService();

  // ============================================================
  // STATE
  // ============================================================

  List<Map<String, dynamic>> _chats = [];

  List<Map<String, String>> _messages = [];

  String? _currentChatId;

  // Current selected chat theme color
  Color _currentChatColor = AppColors.primary;

  bool _isLoading = false;
  bool _isLoadingChats = true;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _initializeCoach();
  }

  // ============================================================
  // INITIALIZE AI COACH
  // ============================================================

  Future<void> _initializeCoach() async {
    await _loadChats();

    if (!mounted) return;

    // ------------------------------------------------------------
    // If previous chats exist:
    // Open the latest chat.
    // ------------------------------------------------------------

    if (_chats.isNotEmpty) {
      await _openChat(_chats.first["id"]);
      return;
    }

    // ------------------------------------------------------------
    // No chats:
    // Start an EMPTY temporary chat.
    //
    // IMPORTANT:
    // Nothing is inserted into Supabase here.
    // ------------------------------------------------------------

    setState(() {
      _currentChatId = null;
      _messages = [];
      _currentChatColor = AppColors.primary;
    });
  }

  // ============================================================
  // LOAD CHATS
  // ============================================================

  Future<void> _loadChats() async {
    try {
      final chats = await _aiCoachService.getChats();

      if (!mounted) return;

      setState(() {
        _chats = chats;
        _isLoadingChats = false;
      });
    } catch (e) {
      debugPrint("Load chats error: $e");

      if (!mounted) return;

      setState(() {
        _isLoadingChats = false;
      });
    }
  }

  // ============================================================
  // START NEW TEMPORARY CHAT
  // ============================================================
  //
  // This does NOT create a Supabase row.
  //
  // A real chat will only be created when the user sends
  // the first message.
  //
  // ============================================================

  void _startNewChat() {
    setState(() {
      _currentChatId = null;
      _messages = [];
      _currentChatColor = AppColors.primary;
    });

    _scrollToBottom();
  }

  // ============================================================
  // OPEN EXISTING CHAT
  // ============================================================

  Future<void> _openChat(String chatId) async {
    try {
      final messages = await _aiCoachService.getMessages(chatId);

      if (!mounted) return;

      final chat = _chats.firstWhere(
        (chat) => chat["id"] == chatId,
        orElse: () => {},
      );

      setState(() {
        _currentChatId = chatId;

        _messages = messages.map((message) {
          return {
            "sender": message["sender"].toString(),
            "message": message["message"].toString(),
          };
        }).toList();

        _currentChatColor = _getChatColor(chat);
      });

      _scrollToBottom();
    } catch (e) {
      debugPrint("Open chat error: $e");
    }
  }

  // ============================================================
  // SEND MESSAGE
  // ============================================================

  Future<void> _sendMessage() async {
    final message = _controller.text.trim();

    if (message.isEmpty || _isLoading) {
      return;
    }

    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      return;
    }

    // ------------------------------------------------------------
    // Clear input
    // ------------------------------------------------------------

    _controller.clear();

    // ------------------------------------------------------------
    // GET CURRENT CHAT
    // ------------------------------------------------------------

    String? chatId = _currentChatId;

    // ------------------------------------------------------------
    // FIRST MESSAGE OF A NEW CHAT
    //
    // Create the database chat ONLY now.
    // ------------------------------------------------------------

    if (chatId == null) {
      try {
        final title = message.length > 35
            ? "${message.substring(0, 35)}..."
            : message;

        final chat = await _aiCoachService.createChat(title: title);

        chatId = chat["id"]?.toString();

        if (chatId == null || chatId.isEmpty) {
          throw Exception("Chat ID was not created");
        }

        if (!mounted) return;

        setState(() {
          _currentChatId = chatId;

          _currentChatColor = _getChatColor(chat);

          // Add to local history.
          _chats.insert(0, chat);
        });
      } catch (e) {
        debugPrint("Create chat error: $e");

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Unable to create chat. Please try again."),
            ),
          );
        }

        return;
      }
    }

    // ------------------------------------------------------------
    // SHOW USER MESSAGE IMMEDIATELY
    // ------------------------------------------------------------

    setState(() {
      _messages.add({"sender": "user", "message": message});

      _isLoading = true;
    });

    _scrollToBottom();

    try {
      // ----------------------------------------------------------
      // SAVE USER MESSAGE
      // ----------------------------------------------------------

      await _aiCoachService.saveMessage(
        chatId: chatId,
        sender: "user",
        message: message,
      );

      // ----------------------------------------------------------
      // SEND TO RAILWAY FASTAPI
      //
      // FastAPI
      //   ↓
      // NLP
      //   ↓
      // ML intent
      //   ↓
      // Entity extraction
      //   ↓
      // Decision engine
      //   ↓
      // Gemini
      // ----------------------------------------------------------

      final response = await _aiCoachService.sendMessage(
        userId: user.id,
        message: message,
      );

      if (!mounted) return;

      // ----------------------------------------------------------
      // SHOW AI RESPONSE
      // ----------------------------------------------------------

      setState(() {
        _messages.add({"sender": "ai", "message": response});

        _isLoading = false;
      });

      _scrollToBottom();

      // ----------------------------------------------------------
      // SAVE AI RESPONSE
      // ----------------------------------------------------------

      await _aiCoachService.saveMessage(
        chatId: chatId,
        sender: "ai",
        message: response,
      );

      // ----------------------------------------------------------
      // REFRESH HISTORY
      // ----------------------------------------------------------

      await _loadChats();

      // Make sure current chat ID remains selected.
      if (mounted) {
        setState(() {
          _currentChatId = chatId;
        });
      }

      _scrollToBottom();
    } catch (e) {
      debugPrint("Send message error: $e");

      if (!mounted) return;

      setState(() {
        _isLoading = false;

        _messages.add({
          "sender": "ai",
          "message": "Something went wrong. Please try again.",
        });
      });

      _scrollToBottom();
    }
  }

  // ============================================================
  // PIN / UNPIN
  // ============================================================

  Future<void> _togglePin(Map<String, dynamic> chat) async {
    try {
      await _aiCoachService.togglePinChat(
        chatId: chat["id"].toString(),
        isPinned: chat["is_pinned"] == true,
      );

      await _loadChats();
    } catch (e) {
      debugPrint("Pin error: $e");
    }
  }

  // ============================================================
  // DELETE CHAT
  // ============================================================

  Future<void> _deleteChat(Map<String, dynamic> chat) async {
    final chatId = chat["id"].toString();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Delete Chat?"),
          content: const Text(
            "This chat and all its messages will be deleted.",
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text("Delete", style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await _aiCoachService.deleteChat(chatId);

      if (!mounted) return;

      setState(() {
        _chats.removeWhere((item) => item["id"].toString() == chatId);
      });

      // ----------------------------------------------------------
      // If current chat was deleted:
      //
      // DO NOT create a database chat.
      // Just start an empty temporary chat.
      // ----------------------------------------------------------

      if (_currentChatId == chatId) {
        _startNewChat();
      }
    } catch (e) {
      debugPrint("Delete chat error: $e");
    }
  }

  // ============================================================
  // CHANGE CHAT COLOR
  // ============================================================

  Future<void> _changeChatColor(Map<String, dynamic> chat) async {
    const colors = [
      AppColors.primary,
      Color(0xFF2563EB),
      Color(0xFF7C3AED),
      Color(0xFFEA580C),
      Color(0xFFDB2777),
      Color(0xFF0891B2),
    ];

    final selectedColor = await showModalBottomSheet<Color>(
      context: context,
      backgroundColor: Colors.white,
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Chat icon color",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),

                const SizedBox(height: 20),

                Wrap(
                  spacing: 18,
                  runSpacing: 18,
                  children: colors.map((color) {
                    final isSelected = _currentChatColor.value == color.value;

                    return GestureDetector(
                      onTap: () {
                        Navigator.pop(context, color);
                      },
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(color: Colors.black87, width: 3)
                              : null,
                        ),
                        child: isSelected
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 15),
              ],
            ),
          ),
        );
      },
    );

    if (selectedColor == null) return;

    // ------------------------------------------------------------
    // Update UI immediately
    // ------------------------------------------------------------

    if (_currentChatId == chat["id"].toString()) {
      setState(() {
        _currentChatColor = selectedColor;
      });
    }

    // ------------------------------------------------------------
    // Save color to Supabase
    // ------------------------------------------------------------

    try {
      await _aiCoachService.updateChatColor(
        chatId: chat["id"].toString(),
        color: selectedColor.value,
      );

      // ----------------------------------------------------------
      // Update local chat object too.
      // This makes sidebar update immediately.
      // ----------------------------------------------------------

      if (!mounted) return;

      setState(() {
        final index = _chats.indexWhere(
          (item) => item["id"].toString() == chat["id"].toString(),
        );

        if (index != -1) {
          _chats[index]["color"] = selectedColor.value;
        }
      });
    } catch (e) {
      debugPrint("Update chat color error: $e");
    }
  }

  // ============================================================
  // SCROLL TO BOTTOM
  // ============================================================

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) {
        return;
      }

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  // ============================================================
  // BUILD
  // ============================================================

  static const double _contentWidth = 760;

  @override
  Widget build(BuildContext context) {
    return AppBackground.main(child: Scaffold(
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Chats',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            _coachAvatar(34),
            const SizedBox(width: 10),
            const Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'FitNova Coach',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  Text(
                    'Fitness, diet and wellness',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'New chat',
            icon: const Icon(Icons.edit_square, size: 21),
            onPressed: _startNewChat,
          ),
          const SizedBox(width: 4),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
      ),
      drawer: _buildSidebar(),
      body: _buildChatBody(),
    ));
  }

  Widget _coachAvatar(double size) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.primary,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.fitness_center_rounded,
        color: Colors.white,
        size: size * 0.5,
      ),
    );
  }

  // ============================================================
  // CHAT BODY
  // ============================================================

  Widget _buildChatBody() {
    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _contentWidth),
          child: Column(
            children: [
              Expanded(
                child: _messages.isEmpty
                    ? _buildNewChatPlaceholder()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final message = _messages[index];

                          return _buildMessageBubble(
                            message["message"] ?? "",
                            message["sender"] == "user",
                          );
                        },
                      ),
              ),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Coach is typing...',
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              _buildInput(),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // MESSAGE BUBBLE
  // ============================================================

  Widget _buildMessageBubble(String message, bool isUser) {
    final bubble = Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
      decoration: BoxDecoration(
        color: isUser ? AppColors.primary : Colors.white,
        border: isUser ? null : Border.all(color: AppColors.border),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isUser ? 16 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 16),
        ),
      ),
      child: SelectableText(
        isUser ? message : toPlainText(message),
        style: TextStyle(
          color: isUser ? Colors.white : AppColors.ink,
          fontSize: 14,
          height: 1.5,
        ),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(
        bottom: 14,
        left: isUser ? 48 : 0,
        right: isUser ? 0 : 24,
      ),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[_coachAvatar(28), const SizedBox(width: 8)],
          Flexible(child: bubble),
        ],
      ),
    );
  }

  // ============================================================
  // NEW CHAT PLACEHOLDER
  // ============================================================

  static const List<(IconData, String)> _starters = [
    (Icons.restaurant_rounded, 'What should I eat after a workout?'),
    (Icons.fitness_center_rounded, 'How can I build muscle safely?'),
    (Icons.bedtime_rounded, 'How much sleep do I need to recover?'),
  ];

  Widget _buildNewChatPlaceholder() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            _coachAvatar(64),
            const SizedBox(height: 18),
            const Text(
              'How can I help you today?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Ask about your health, diet or workout.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
            const SizedBox(height: 24),
            for (final starter in _starters)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: Icon(
                      starter.$1,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      starter.$2,
                      style: const TextStyle(fontSize: 13),
                    ),
                    onTap: () {
                      _controller.text = starter.$2;
                      _sendMessage();
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // INPUT
  // ============================================================

  Widget _buildInput() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) {
                if (!_isLoading) _sendMessage();
              },
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Message your coach',
                filled: true,
                fillColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(
            tooltip: 'Send',
            onPressed: _isLoading ? null : _sendMessage,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              fixedSize: const Size(48, 48),
            ),
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SIDEBAR
  // ============================================================

  Widget _buildSidebar() {
    return Drawer(
      width: 300,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Your chats',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);

                    // Does NOT create a database row.
                    _startNewChat();
                  },
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('New chat'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (_isLoadingChats)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_chats.isEmpty)
              const Expanded(
                child: Center(
                  child: Text(
                    'No chats yet',
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ),
              )
            else ...[
              if (_chats.any((chat) => chat["is_pinned"] == true))
                _buildChatSection("PINNED", true),
              _buildChatSection("RECENT", false),
              if (_chats.every((chat) => chat["is_pinned"] == true))
                const Spacer(),
            ],
            const Divider(height: 1, color: AppColors.border),
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Chats older than 30 days are removed automatically.',
                style: TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // CHAT SECTION
  // ============================================================

  Widget _buildChatSection(String title, bool pinned) {
    final chats = _chats.where((chat) {
      final isPinned = chat["is_pinned"] == true;

      return pinned ? isPinned : !isPinned;
    }).toList();

    // ------------------------------------------------------------
    // No chats
    // ------------------------------------------------------------

    if (chats.isEmpty) {
      return const SizedBox();
    }

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          // ========================================================
          // SECTION TITLE
          // ========================================================
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),

            child: Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
                color: Colors.black54,
              ),
            ),
          ),

          // ========================================================
          // CHAT LIST
          // ========================================================
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),

              itemCount: chats.length,

              itemBuilder: (context, index) {
                final chat = chats[index];

                final isCurrent = chat["id"].toString() == _currentChatId;

                final color = _getChatColor(chat);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),

                  child: ListTile(
                    dense: true,
                    selected: isCurrent,
                    selectedTileColor: AppColors.tint,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    contentPadding: const EdgeInsets.only(left: 12, right: 0),
                    horizontalTitleGap: 10,

                    // =================================================
                    // OPEN CHAT
                    // =================================================
                    onTap: () async {
                      Navigator.pop(context);

                      await _openChat(chat["id"].toString());
                    },

                    // =================================================
                    // CHAT ICON
                    // =================================================
                    leading: Icon(
                      chat["is_pinned"] == true
                          ? Icons.push_pin_rounded
                          : Icons.chat_bubble_outline_rounded,
                      color: color,
                      size: 18,
                    ),

                    // =================================================
                    // TITLE
                    // =================================================
                    title: Text(
                      chat["title"] ?? "New Chat",

                      maxLines: 1,

                      overflow: TextOverflow.ellipsis,

                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink,
                      ),
                    ),

                    // =================================================
                    // DATE
                    // =================================================
                    subtitle: _buildChatDate(chat),

                    // =================================================
                    // MENU
                    // =================================================
                    trailing: PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded, size: 20),

                      onSelected: (value) {
                        if (value == "pin") {
                          _togglePin(chat);
                        }

                        if (value == "color") {
                          _changeChatColor(chat);
                        }

                        if (value == "delete") {
                          _deleteChat(chat);
                        }
                      },

                      itemBuilder: (context) {
                        final pinned = chat["is_pinned"] == true;

                        return [
                          // ==========================================
                          // PIN
                          // ==========================================
                          PopupMenuItem(
                            value: "pin",

                            child: Row(
                              children: [
                                Icon(
                                  pinned
                                      ? Icons.push_pin_rounded
                                      : Icons.push_pin_outlined,
                                  size: 19,
                                ),

                                const SizedBox(width: 10),

                                Text(pinned ? "Unpin" : "Pin"),
                              ],
                            ),
                          ),

                          // ==========================================
                          // COLOR
                          // ==========================================
                          const PopupMenuItem(
                            value: "color",

                            child: Row(
                              children: [
                                Icon(Icons.palette_outlined, size: 19),

                                SizedBox(width: 10),

                                Text("Icon color"),
                              ],
                            ),
                          ),

                          // ==========================================
                          // DELETE
                          // ==========================================
                          const PopupMenuItem(
                            value: "delete",

                            child: Row(
                              children: [
                                Icon(
                                  Icons.delete_outline,
                                  size: 19,
                                  color: Colors.red,
                                ),

                                SizedBox(width: 10),

                                Text(
                                  "Delete",
                                  style: TextStyle(color: Colors.red),
                                ),
                              ],
                            ),
                          ),
                        ];
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CHAT DATE
  // ============================================================

  Widget? _buildChatDate(Map<String, dynamic> chat) {
    final updatedAt = chat["updated_at"];

    if (updatedAt == null) {
      return null;
    }

    final date = DateTime.tryParse(updatedAt.toString());

    if (date == null) {
      return null;
    }

    final local = date.toLocal();

    return Text(
      "${local.day}/${local.month}/${local.year}",

      style: const TextStyle(fontSize: 10, color: Colors.black45),
    );
  }

  // ============================================================
  // CHAT COLOR
  // ============================================================

  // Chats saved with the old purple default follow the app theme.
  Color _themedColor(int value) =>
      Color(value == 0xFF7652E8 || value == 0xFF245B47 ? 0xFF235844 : value);

  Color _getChatColor(Map<String, dynamic> chat) {
    final value = chat["color"];

    // Default color
    if (value == null) {
      return AppColors.primary;
    }

    // Supabase integer
    if (value is int) {
      return _themedColor(value);
    }

    // Supabase may return number as String
    if (value is String) {
      final parsed = int.tryParse(value);

      if (parsed != null) {
        return _themedColor(parsed);
      }
    }

    return AppColors.primary;
  }

  // ============================================================
  // EMPTY CHATS
  // ============================================================

  // Widget _buildEmptyChats() {
  //   return Center(
  //     child: Column(
  //       mainAxisAlignment: MainAxisAlignment.center,
  //       children: [
  //         Icon(
  //           Icons.chat_bubble_outline_rounded,
  //           size: 45,
  //           color: _currentChatColor,
  //         ),

  //         const SizedBox(height: 12),

  //         const Text(
  //           "No chats yet",
  //           style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
  //         ),

  //         const SizedBox(height: 6),

  //         const Text(
  //           "Start a new conversation.",
  //           style: TextStyle(fontSize: 12, color: Colors.black54),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();

    super.dispose();
  }
}
