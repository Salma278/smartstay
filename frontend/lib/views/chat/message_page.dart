import 'package:flutter/material.dart';
import 'package:smartstay/widgets/empty_state.dart';
import 'package:smartstay/widgets/inputs/app_search_field.dart';
import 'package:smartstay/widgets/lists/chip_list.dart';
import 'package:smartstay/widgets/section_title.dart';


class MessagePage extends StatefulWidget {
  const MessagePage({super.key});

  @override
  State<MessagePage> createState() => _MessagePageState();
}

class ChatUser {
  final String name;
  final String lastMessage;
  final String time;
  final String? image;
  final bool isOnline;
  final int unreadCount;
  final bool isPinned;
  final String role;
  final String propertyTitle;
  final String propertyPrice;
  final String propertyLocation;
  final bool hasAttachment;
  final bool isSeen;

  ChatUser({
    required this.name,
    required this.lastMessage,
    required this.time,
    this.image,
    required this.isOnline,
    required this.unreadCount,
    required this.isPinned,
    required this.role,
    required this.propertyTitle,
    required this.propertyPrice,
    required this.propertyLocation,
    required this.hasAttachment,
    required this.isSeen,
  });
}

class _MessagePageState extends State<MessagePage> {
  static const Color _primaryColor = Color(0xFF1E4ED8);
  static const Color _bgColor = Color(0xFFF6F6F6);
  static const Color _textDark = Color(0xFF202020);
  static const Color _textGrey = Color(0xFF7B7B7B);

  final TextEditingController _searchController = TextEditingController();

  String selectedTab = "All";

  final List<String> tabs = const ["All", "Unread", "Pinned"];

  final List<ChatUser> chats = [
    ChatUser(
      name: "Roudeyna Fathallah",
      lastMessage: "Bonjour, l'appartement est toujours disponible.",
      time: "09:24",
      image: null,
      isOnline: true,
      unreadCount: 2,
      isPinned: true,
      role: "Owner",
      propertyTitle: "Colocation Manouba",
      propertyPrice: "300 dt / month",
      propertyLocation: "Manouba",
      hasAttachment: true,
      isSeen: false,
    ),
    ChatUser(
      name: "Sonia Ben Ali",
      lastMessage: "Merci, je vous envoie plus de photos.",
      time: "08:40",
      image: null,
      isOnline: false,
      unreadCount: 0,
      isPinned: false,
      role: "Owner",
      propertyTitle: "Studio Sfax",
      propertyPrice: "500 dt / month",
      propertyLocation: "Sfax",
      hasAttachment: true,
      isSeen: true,
    ),
    ChatUser(
      name: "Ahmed Trabelsi",
      lastMessage: "La visite est possible demain après-midi.",
      time: "Hier",
      image: null,
      isOnline: true,
      unreadCount: 1,
      isPinned: false,
      role: "Owner",
      propertyTitle: "Apartment Centre Ville",
      propertyPrice: "650 dt / month",
      propertyLocation: "Tunis",
      hasAttachment: false,
      isSeen: false,
    ),
    ChatUser(
      name: "Salma Jlassi",
      lastMessage: "D'accord, j'attends votre confirmation.",
      time: "Hier",
      image: null,
      isOnline: false,
      unreadCount: 0,
      isPinned: true,
      role: "Owner",
      propertyTitle: "Room Ariana",
      propertyPrice: "250 dt / month",
      propertyLocation: "Ariana",
      hasAttachment: false,
      isSeen: true,
    ),
  ];

  List<ChatUser> get filteredChats {
    final query = _searchController.text.trim().toLowerCase();

    return chats.where((chat) {
      final matchesSearch =
          chat.name.toLowerCase().contains(query) ||
          chat.lastMessage.toLowerCase().contains(query) ||
          chat.propertyTitle.toLowerCase().contains(query) ||
          chat.propertyLocation.toLowerCase().contains(query);

      final matchesTab =
          selectedTab == "All" ||
          (selectedTab == "Unread" && chat.unreadCount > 0) ||
          (selectedTab == "Pinned" && chat.isPinned);

      return matchesSearch && matchesTab;
    }).toList();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = filteredChats;

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const SizedBox(height: 10),
                _buildTopBar(),
                const SizedBox(height: 18),
                _buildHeader(),
                const SizedBox(height: 18),
                _buildSearchBar(),
                const SizedBox(height: 14),
                _buildTabs(),
                const SizedBox(height: 20),
                SectionTitle(
                  title: "Recent Chats",
                  actionText: "$results.length results",
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: results.isEmpty
                      ? const EmptyState(
                          icon: Icons.forum_outlined,
                          title: "Aucune conversation trouvée",
                          subtitle: "Essayez un autre mot-clé ou filtre.",
                        )
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 100),
                          itemCount: results.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final chat = results[index];
                            return ChatCard(
                              chat: chat,
                              primaryColor: _primaryColor,
                              onTap: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ChatConversationPage(chat: chat),
                                  ),
                                );
                                setState(() {});
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
            Positioned(right: 22, bottom: 24, child: _buildAiFloatingButton()),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _iconBox(
            child: const Center(
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: _textDark,
                size: 20,
              ),
            ),
          ),
          const Spacer(),
          const Text(
            "Chat",
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: _textDark,
            ),
          ),
          const Spacer(),
          _iconBox(
            child: const Center(
              child: Icon(Icons.more_horiz_rounded, color: _textDark, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox({required Widget child}) {
    return Container(
      height: 48,
      width: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildHeader() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Messages",
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: _textDark,
              height: 1.15,
            ),
          ),
          SizedBox(height: 8),
          Text(
            "Discutez avec les propriétaires, partagez des documents et gérez vos conversations facilement.",
            style: TextStyle(
              fontSize: 14,
              color: _textGrey,
              height: 1.6,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: AppSearchField(
        controller: _searchController,
        hint: "Search conversations...",
        onChanged: (_) => setState(() {}),
        onChangedClear: () {
          _searchController.clear();
          setState(() {});
        },
      ),
    );
  }

  Widget _buildTabs() {
    return ChipList(
      items: tabs,
      selectedItem: selectedTab,
      onSelected: (value) {
        setState(() {
          selectedTab = value;
        });
      },
      padding: const EdgeInsets.symmetric(horizontal: 18),
    );
  }

  Widget _buildAiFloatingButton() {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AiChatPage()),
        );
      },
      child: Container(
        height: 64,
        width: 64,
        decoration: BoxDecoration(
          color: _primaryColor,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: _primaryColor.withOpacity(0.30),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Center(
              child: Icon(
                Icons.smart_toy_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
            Positioned(
              top: 5,
              right: 5,
              child: Container(
                height: 12,
                width: 12,
                decoration: BoxDecoration(
                  color: Colors.redAccent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChatCard extends StatelessWidget {
  final ChatUser chat;
  final VoidCallback onTap;
  final Color primaryColor;

  const ChatCard({
    super.key,
    required this.chat,
    required this.onTap,
    required this.primaryColor,
  });

  String _getInitials(String name) {
    final parts = name.trim().split(" ");
    if (parts.length >= 2) {
      return "${parts[0][0]}${parts[1][0]}".toUpperCase();
    }
    return name.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 64,
                  width: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFDFE8FF), Color(0xFFF1F4FF)],
                    ),
                  ),
                  child: chat.image != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: Image.asset(
                            chat.image!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) {
                              return Center(
                                child: Text(
                                  _getInitials(chat.name),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                    color: Color(0xFF1E4ED8),
                                  ),
                                ),
                              );
                            },
                          ),
                        )
                      : Center(
                          child: Text(
                            _getInitials(chat.name),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                              color: Color(0xFF1E4ED8),
                            ),
                          ),
                        ),
                ),
                if (chat.isOnline)
                  Positioned(
                    right: -1,
                    bottom: -1,
                    child: Container(
                      height: 16,
                      width: 16,
                      decoration: BoxDecoration(
                        color: const Color(0xFF34C759),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                chat.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF242424),
                                ),
                              ),
                            ),
                            if (chat.isPinned) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.push_pin_rounded,
                                size: 15,
                                color: Color(0xFF1E4ED8),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        chat.time,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade500,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F4FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          chat.role,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E4ED8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "${chat.propertyTitle} • ${chat.propertyPrice}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (chat.hasAttachment) ...[
                        const Icon(
                          Icons.attach_file_rounded,
                          size: 16,
                          color: Color(0xFF1E4ED8),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Expanded(
                        child: Text(
                          chat.lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: chat.isSeen
                                ? Colors.grey.shade600
                                : const Color(0xFF202020),
                            fontWeight: chat.isSeen
                                ? FontWeight.w500
                                : FontWeight.w700,
                            height: 1.4,
                          ),
                        ),
                      ),
                      if (chat.unreadCount > 0) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: primaryColor,
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: [
                              BoxShadow(
                                color: primaryColor.withOpacity(0.25),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            "${chat.unreadCount}",
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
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

class ChatConversationPage extends StatefulWidget {
  final ChatUser chat;

  const ChatConversationPage({super.key, required this.chat});

  @override
  State<ChatConversationPage> createState() => _ChatConversationPageState();
}

class _ChatConversationPageState extends State<ChatConversationPage> {
  static const Color _primaryColor = Color(0xFF1E4ED8);
  static const Color _bgColor = Color(0xFFF6F6F6);
  static const Color _textDark = Color(0xFF202020);
  static const Color _textGrey = Color(0xFF7B7B7B);

  final TextEditingController _messageController = TextEditingController();

  final List<Map<String, dynamic>> messages = [
    {
      "isMe": false,
      "text": "Bonjour, l'appartement est-il encore disponible ?",
      "time": "09:10",
      "type": "text",
    },
    {
      "isMe": true,
      "text": "Bonjour, oui il est toujours disponible.",
      "time": "09:12",
      "type": "text",
    },
    {
      "isMe": false,
      "text": "Je vous envoie aussi le contrat en PDF.",
      "time": "09:14",
      "type": "file",
      "fileName": "contrat_location.pdf",
    },
    {
      "isMe": true,
      "text": "Merci, je souhaite visiter demain si possible.",
      "time": "09:16",
      "type": "text",
    },
  ];

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      messages.add({"isMe": true, "text": text, "time": "Now", "type": "text"});
      _messageController.clear();
    });
  }

  void _sendFileMessage() {
    setState(() {
      messages.add({
        "isMe": true,
        "text": "Document envoyé",
        "time": "Now",
        "type": "file",
        "fileName": "piece_jointe.pdf",
      });
    });
  }

  void _showReportDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Signaler"),
          content: const Text(
            "Voulez-vous signaler cette conversation ou ce contenu ?",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Annuler"),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(backgroundColor: _primaryColor),
              child: const Text(
                "Signaler",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  String _getInitials(String name) {
    final parts = name.trim().split(" ");
    if (parts.length >= 2) {
      return "${parts[0][0]}${parts[1][0]}".toUpperCase();
    }
    return name.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final chat = widget.chat;

    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  _circleIcon(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    height: 48,
                    width: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFDFE8FF), Color(0xFFF1F4FF)],
                      ),
                    ),
                    child: chat.image != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.asset(
                              chat.image!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) {
                                return Center(
                                  child: Text(
                                    _getInitials(chat.name),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: _primaryColor,
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        : Center(
                            child: Text(
                              _getInitials(chat.name),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: _primaryColor,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          chat.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _textDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          "${chat.role} • ${chat.isOnline ? "Online" : "Offline"}",
                          style: TextStyle(
                            fontSize: 12,
                            color: chat.isOnline
                                ? const Color(0xFF34C759)
                                : _textGrey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _circleIcon(icon: Icons.call_rounded, onTap: () {}),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildPropertyCard(chat),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.builder(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final item = messages[index];
                  final isMe = item["isMe"] as bool;
                  final type = item["type"] as String;

                  return Align(
                    alignment: isMe
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.76,
                      ),
                      decoration: BoxDecoration(
                        color: isMe ? _primaryColor : Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isMe ? 18 : 6),
                          bottomRight: Radius.circular(isMe ? 6 : 18),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: type == "file"
                          ? _buildFileBubble(item, isMe)
                          : _buildTextBubble(item, isMe),
                    ),
                  );
                },
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildPropertyCard(ChatUser chat) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              height: 58,
              width: 58,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F4FF),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.home_work_rounded,
                color: _primaryColor,
                size: 28,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chat.propertyTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: _textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "${chat.propertyLocation} • ${chat.propertyPrice}",
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: _textGrey,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: _showReportDialog,
              child: Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F8FC),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.report_gmailerrorred_rounded,
                  color: Colors.redAccent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextBubble(Map<String, dynamic> item, bool isMe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item["text"],
          style: TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: isMe ? Colors.white : _textDark,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          item["time"],
          style: TextStyle(
            fontSize: 10.5,
            color: isMe ? Colors.white.withOpacity(0.75) : Colors.grey.shade500,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildFileBubble(Map<String, dynamic> item, bool isMe) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              height: 38,
              width: 38,
              decoration: BoxDecoration(
                color: isMe
                    ? Colors.white.withOpacity(0.18)
                    : const Color(0xFFF1F4FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.picture_as_pdf_rounded,
                color: isMe ? Colors.white : _primaryColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                item["fileName"] ?? "document.pdf",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  color: isMe ? Colors.white : _textDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          item["text"],
          style: TextStyle(
            fontSize: 12.5,
            height: 1.5,
            color: isMe ? Colors.white.withOpacity(0.92) : Colors.grey.shade700,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          item["time"],
          style: TextStyle(
            fontSize: 10.5,
            color: isMe ? Colors.white.withOpacity(0.75) : Colors.grey.shade500,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
      decoration: BoxDecoration(
        color: _bgColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.emoji_emotions_outlined,
                    color: Colors.grey.shade500,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: const InputDecoration(
                        hintText: "Write a message...",
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _sendFileMessage,
                    child: Icon(
                      Icons.attach_file_rounded,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _sendMessage,
            child: Container(
              height: 58,
              width: 58,
              decoration: BoxDecoration(
                color: _primaryColor,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: _primaryColor.withOpacity(0.24),
                    blurRadius: 14,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleIcon({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(100),
      child: Container(
        height: 46,
        width: 46,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, color: _textDark, size: 21),
      ),
    );
  }
}

class AiChatPage extends StatefulWidget {
  const AiChatPage({super.key});

  @override
  State<AiChatPage> createState() => _AiChatPageState();
}

class _AiChatPageState extends State<AiChatPage> {
  static const Color _primaryColor = Color(0xFF1E4ED8);
  static const Color _bgColor = Color(0xFFF6F6F6);
  static const Color _textDark = Color(0xFF202020);

  final TextEditingController _controller = TextEditingController();

  final List<Map<String, dynamic>> messages = [
    {
      "isMe": false,
      "text":
          "Bonjour 👋 Je suis votre assistant IA. Je peux vous aider à rédiger un message, demander une visite ou comparer des logements.",
      "time": "Now",
    },
  ];

  final List<String> quickActions = const [
    "Demander disponibilité",
    "Planifier une visite",
    "Demander plus de photos",
    "Demander le contrat",
  ];

  void _sendMessage() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    setState(() {
      messages.add({"isMe": true, "text": text, "time": "Now"});

      messages.add({
        "isMe": false,
        "text":
            "Merci. Ici vous pouvez connecter plus tard votre vraie IA pour répondre automatiquement.",
        "time": "Now",
      });

      _controller.clear();
    });
  }

  void _useQuickAction(String text) {
    setState(() {
      _controller.text = text;
      _controller.selection = TextSelection.fromPosition(
        TextPosition(offset: _controller.text.length),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  _circleButton(
                    icon: Icons.arrow_back_ios_new_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    height: 48,
                    width: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F4FF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.smart_toy_rounded,
                      color: _primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "AI Assistant",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _textDark,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "Online",
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.green,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 42,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                scrollDirection: Axis.horizontal,
                itemCount: quickActions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final action = quickActions[index];
                  return GestureDetector(
                    onTap: () => _useQuickAction(action),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          action,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _textDark,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: messages.length,
                itemBuilder: (context, index) {
                  final message = messages[index];
                  final isMe = message["isMe"] as bool;

                  return Align(
                    alignment: isMe
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.75,
                      ),
                      decoration: BoxDecoration(
                        color: isMe ? _primaryColor : Colors.white,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isMe ? 18 : 6),
                          bottomRight: Radius.circular(isMe ? 6 : 18),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Text(
                        message["text"],
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: isMe ? Colors.white : _textDark,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 58,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: _controller,
                        decoration: const InputDecoration(
                          hintText: "Ask AI assistant...",
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: _sendMessage,
                    child: Container(
                      height: 58,
                      width: 58,
                      decoration: BoxDecoration(
                        color: _primaryColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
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

  Widget _circleButton({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(100),
      child: Container(
        height: 46,
        width: 46,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, color: _textDark, size: 21),
      ),
    );
  }
}
