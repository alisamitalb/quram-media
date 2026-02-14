import 'dart:async'; // For Completer and Future
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_ui_firestore/firebase_ui_firestore.dart';
import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:video_player/video_player.dart';


class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {

  final TextEditingController _messageController = TextEditingController();
  final FocusNode _messageFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController(); // To potentially scroll down

  // State variables for device ID management
  String? _deviceId;
  Future<String?>? _deviceIdFuture; // Use Future to handle async loading
  static const String _deviceIdPrefKey = 'unique_support_device_id_v1'; // Key for storage

  // Firestore instance and collection reference
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final CollectionReference<Map<String, dynamic>> _messagesCollection;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _messagesCollection = _firestore.collection('support_chats'); // Use a descriptive name
    _deviceIdFuture = _initializeDeviceId(); // Start fetching/loading the ID
  }

  @override
  void dispose() {
    _messageController.dispose();
    _messageFocusNode.dispose();
    _scrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // --- Lifecycle Observer (Optional: for focus handling on resume) ---
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Optional: Refocus input field when app resumes if it was focused before
      // if (_messageFocusNode.hasFocus) {
      //   _messageFocusNode.requestFocus();
      // }
    }
  }

  // --- Device ID Logic ---
  Future<String?> _initializeDeviceId() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      String? storedId = prefs.getString(_deviceIdPrefKey);

      if (storedId != null && storedId.isNotEmpty) {
        debugPrint("Device ID loaded from cache: $storedId");
        _deviceId = storedId; // Set the state variable directly
        return storedId;
      } else {
        debugPrint("Device ID not cached, fetching...");
        final deviceInfo = DeviceInfoPlugin();
        String? fetchedId;

        if (Platform.isAndroid) {
          final androidInfo = await deviceInfo.androidInfo;
          // Use androidInfo.id (sometimes called ANDROID_ID)
          // Note: Can be null or change on factory reset/some devices.
          fetchedId = androidInfo.id;
          debugPrint("Fetched Android ID: $fetchedId");
        } else if (Platform.isIOS) {
          final iosInfo = await deviceInfo.iosInfo;
          // identifierForVendor is unique per app vendor per device.
          // Stays same unless all apps from vendor are removed.
          fetchedId = iosInfo.identifierForVendor;
          debugPrint("Fetched iOS IDFV: $fetchedId");
        } else {
          debugPrint("Unsupported platform for persistent device ID. Generating temporary.");
          // Fallback: Generate a temporary UUID if needed for other platforms
          // import 'package:uuid/uuid.dart'; fetchedId = Uuid().v4();
          throw Exception("منصة غير مدعومة للحصول على معرف ثابت للجهاز.");
        }

        if (fetchedId != null && fetchedId.isNotEmpty) {
          await prefs.setString(_deviceIdPrefKey, fetchedId); // Cache the ID
          debugPrint("Device ID fetched and cached: $fetchedId");
          _deviceId = fetchedId; // Set the state variable
          return fetchedId;
        } else {
          debugPrint("Failed to fetch a valid device ID.");
          throw Exception("فشل في الحصول على معرف صالح للجهاز.");
        }
      }
    } catch (e) {
      debugPrint("Error getting/loading device ID: $e");
      // Rethrow the exception so the FutureBuilder can catch it
      rethrow;
    }
  }

  // --- Send Message Logic ---
  Future<void> _sendMessage() async {
    final messageText = _messageController.text.trim();

    // Ensure device ID is loaded before allowing send
    if (_deviceId == null || _deviceId!.isEmpty) {
      _showFeedbackSnackbar('لا يمكن الإرسال: جاري تحديد الجهاز...', isError: true);
      return;
    }
    if (messageText.isEmpty) {
      _showFeedbackSnackbar('الرجاء كتابة رسالة.', isError: false); // Not an error, just guidance
      return;
    }

    // Optimistic UI: Clear field immediately
    _messageController.clear();
    // Keep focus for easy next message
    _messageFocusNode.requestFocus();
    // Optional: Scroll down if needed (FirestoreListView handles most cases)
    // _scrollToBottom();

    try {
      await _messagesCollection.doc(_deviceId).collection("messages").add({
        'text': messageText,
        'deviceId': _deviceId, // Associate message with this device
        'timestamp': FieldValue.serverTimestamp(), // Reliable server time
        'senderType': 'user', // Explicitly mark as user message
        'platform': Platform.operatingSystem, // Store OS (android, ios, etc.)
        'isReadByAdmin': false, // Optional: Track if admin saw it
      });
    
      // Optional: Success feedback snackbar (usually not needed for chat)
      // _showFeedbackSnackbar('تم إرسال الرسالة بنجاح.', isError: false);

    } catch (e) {
      debugPrint('Error sending message: $e');
      _showFeedbackSnackbar('حدث خطأ أثناء إرسال الرسالة.', isError: true);
      // Optional: Restore message text on failure?
      // _messageController.text = messageText;
    }
  }

  // --- UI Building Blocks ---

  // Helper for showing Snackbars
  void _showFeedbackSnackbar(String message, {required bool isError}) {
    if (!mounted) return; // Check if the widget is still in the tree
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.secondary, // Use theme colors
        behavior: SnackBarBehavior.floating, // More modern look
      ),
    );
  }

  // Build the main body based on Device ID loading state
  Widget _buildBody(BuildContext context) {
    return FutureBuilder<String?>(
      future: _deviceIdFuture,
      builder: (context, snapshot) {
        // 1. Handle Loading State
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text("جاري تهيئة المحادثة..."),
              ],
            ),
          );
        }

        // 2. Handle Error State
        if (snapshot.hasError || snapshot.data == null || snapshot.data!.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 60),
                  const SizedBox(height: 16),
                  Text(
                    "خطأ في تحديد الجهاز",
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Theme.of(context).colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    snapshot.error?.toString() ?? "لم يتم العثور على معرف صالح.", // Show specific error
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text("إعادة المحاولة"),
                      onPressed: () {
                        // Retry fetching the ID
                        setState(() {
                          _deviceIdFuture = _initializeDeviceId();
                        });
                      },
                      style: ElevatedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.onError,
                        backgroundColor: Theme.of(context).colorScheme.error,
                      )
                  )
                ],
              ),
            ),
          );
        }

        // 3. Success State - Device ID is available (_deviceId is set)
        // We can now build the chat interface
        return _buildChatInterface(context);
      },
    );
  }

  // Build the actual chat list and input area
  Widget _buildChatInterface(BuildContext context) {
    // Ensure _deviceId is not null here due to FutureBuilder logic
    final messagesQuery = _messagesCollection
        .doc(_deviceId)
        .collection('messages')
        .orderBy('timestamp', descending: true);


    return Column(
      children: [
        // --- Message List ---
        Expanded(
          child: FirestoreListView<Map<String, dynamic>>(
            query: messagesQuery,
            reverse: true, // Crucial for chat UI (shows latest at bottom)
            controller: _scrollController, // Attach scroll controller
            padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 8.0),
            itemBuilder: (context, snapshot) {
              if (!snapshot.exists) {
                // This case should ideally not happen with FirestoreListView
                return const SizedBox.shrink(); // Or a placeholder
              }
              final data = snapshot.data();
              final bool isUserMessage = data['senderType'] == 'user';
              final String? messageText = data['text'];
              final String? fileUrl = data['fileUrl'];
              final String? fileType = data['fileType']; // لازم ترسله من الدالة السابقة كـ 'image' أو 'video'
              final Timestamp? timestamp = data['timestamp'];
              final bool? isReadByAdmin = data['isReadByAdmin'];

              return _MessageBubble(
                text: messageText,
                fileUrl: fileUrl,
                fileType: fileType,
                isUser: isUserMessage,
                timestamp: timestamp?.toDate(),
                isRead: isReadByAdmin,
                key: ValueKey(snapshot.id),
              );

            },
            loadingBuilder: (context) => const Center(child: CircularProgressIndicator()),
            errorBuilder: (context, error, stackTrace) {
              debugPrint("FirestoreListView Error: $error\n$stackTrace");
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text('حدث خطأ أثناء تحميل الرسائل.\n$error', textAlign: TextAlign.center),
                ),
              );
            },
            emptyBuilder: (context) => Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.chat_bubble_outline, size: 70, color: Theme.of(context).colorScheme.secondary),
                  const SizedBox(height: 16),
                  Text(
                    'لا توجد رسائل',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Theme.of(context).hintColor),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'ابدأ المحادثة بإرسال رسالة أدناه.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).hintColor),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),

        // --- Input Area Separator ---
        Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.5)),

        // --- Message Input Area ---
        _buildMessageInputArea(context),
      ],
    );
  }
  Future<void> _pickAndSendFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.media, // يسمح باختيار صور وفيديوهات
    );

    if (result != null && result.files.single.path != null) {
      final file = File(result.files.single.path!);
      final fileName = result.files.single.name;

      try {
        // رفع الملف إلى Firebase Storage
        final ref = FirebaseStorage.instance
            .ref('chat_uploads/${DateTime.now().millisecondsSinceEpoch}_$fileName');
        await ref.putFile(file);

        // جلب رابط التحميل بعد الرفع
        final downloadUrl = await ref.getDownloadURL();

        // إرسال رسالة تحتوي رابط الملف في قاعدة بيانات Firestore
        await _messagesCollection.doc(_deviceId).collection("messages").add({
          'text': null,            // لا توجد رسالة نصية هنا
          'fileUrl': downloadUrl,  // رابط الملف المرفوع
          'fileName': fileName,    // اسم الملف (اختياري)
          'deviceId': _deviceId,
          'timestamp': FieldValue.serverTimestamp(),
          'senderType': 'user',
          'platform': Platform.operatingSystem,
          'isReadByAdmin': false,
        });

        _showFeedbackSnackbar('تم إرسال الملف بنجاح.', isError: false);
      } catch (e) {
        _showFeedbackSnackbar('فشل في رفع الملف.', isError: true);
      }
    }
  }


  // Build the text input field and send button
  Widget _buildMessageInputArea(BuildContext context) {
    return Material( // Use Material for elevation/shadow consistency
      elevation: 8.0, // Add shadow effect
      color: Theme.of(context).cardColor, // Use card color for background
      child: SafeArea( // Avoid system intrusions (like home bar)
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end, // Align items vertically at bottom
            children: [
              IconButton(
                icon: const Icon(Icons.attach_file),
                tooltip: 'إرفاق صورة أو فيديو',
                onPressed: _pickAndSendFile,
              ),

              // --- Text Input Field ---
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 120), // Limit height
                  child: TextField(
                    controller: _messageController,
                    focusNode: _messageFocusNode,
                    textCapitalization: TextCapitalization.sentences,
                    keyboardType: TextInputType.multiline,
                    maxLines: null, // Allows wrapping

                    decoration: InputDecoration(
                      hintText: "اكتب رسالتك هنا...",

                      filled: true,
                      // Use a slightly different fill for contrast
                      fillColor: Theme.of(context).colorScheme.surface.withOpacity(0.8),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24.0),
                        borderSide: BorderSide.none, // Clean look
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    ),
                    onSubmitted: (_) => _sendMessage(), // Send on keyboard action
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // --- Send Button ---
              FloatingActionButton.small( // Use small FAB for compact look
                onPressed: _sendMessage,
                tooltip: 'إرسال',
                elevation: 2.0,
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                shape: const CircleBorder(), // Ensure it's perfectly circular
                child: const Padding(
                  padding: EdgeInsets.only(left: 2.0), // Adjust icon position for RTL if needed
                  child: Icon(Icons.send_rounded, size: 22),
                ),
              ),
              // IconButton alternative:
              // CircleAvatar(
              //   radius: 22,
              //   backgroundColor: Theme.of(context).colorScheme.primary,
              //   child: IconButton(
              //     padding: EdgeInsets.zero,
              //     icon: const Icon(Icons.send_rounded, size: 24),
              //     color: Theme.of(context).colorScheme.onPrimary,
              //     onPressed: _sendMessage,
              //     tooltip: 'إرسال',
              //   ),
              // ),
            ],
          ),
        ),
      ),
    );
  }


  // --- Main Build Method ---
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("الدعم الفني والاقتراحات"),
        titleTextStyle: TextStyle( // Customize title style
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 18, // Slightly smaller is often cleaner
            fontWeight: FontWeight.w500),
        elevation: 1.0, // Subtle shadow
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor ?? Theme.of(context).colorScheme.surface,
      ),
      body: _buildBody(context), // Build body based on loading/error/success state
      // Optional: Add a background color if needed
      // backgroundColor: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.3),
    );
  }
}


// --- Separate Widget for Message Bubble (for better structure) ---

enum MessageType { text, image, video }

class _MessageBubble extends StatefulWidget {
  final String? text;
  final String? fileUrl;
  final String? fileType; // 'image', 'video', or null
  final bool isUser;
  final DateTime? timestamp;
  final bool? isRead;

  const _MessageBubble({
    Key? key,
    this.text,
    this.fileUrl,
    this.fileType,
    required this.isUser,
    this.timestamp,
     this.isRead,
  }) : super(key: key);

  @override
  State<_MessageBubble> createState() => _MessageBubbleState();
}

class _MessageBubbleState extends State<_MessageBubble> {
  VideoPlayerController? _videoController;
  Future<void>? _initializeVideoPlayerFuture;

  @override
  void initState() {
    super.initState();

    if (widget.fileType == 'video' && widget.fileUrl != null) {
      _videoController = VideoPlayerController.network(widget.fileUrl!);
      _initializeVideoPlayerFuture = _videoController!.initialize().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget content;

    if (widget.fileType == 'image' && widget.fileUrl != null) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          widget.fileUrl!,
          width: 250,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return const Icon(Icons.broken_image, size: 64, color: Colors.grey);
          },
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const SizedBox(
              height: 150,
              child: Center(child: CircularProgressIndicator()),
            );
          },
        ),
      );
    } else if (widget.fileType == 'video' && widget.fileUrl != null) {
      content = _videoController != null
          ? FutureBuilder(
        future: _initializeVideoPlayerFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            return GestureDetector(
              onTap: () {
                setState(() {
                  if (_videoController!.value.isPlaying) {
                    _videoController!.pause();
                  } else {
                    _videoController!.play();
                  }
                });
              },
              child: AspectRatio(
                aspectRatio: _videoController!.value.aspectRatio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(_videoController!),
                    if (!_videoController!.value.isPlaying)
                      const Icon(Icons.play_circle, size: 64, color: Colors.white),
                  ],
                ),
              ),
            );
          } else {
            return const SizedBox(
              height: 150,
              child: Center(child: CircularProgressIndicator()),
            );
          }
        },
      )
          : const Text('فشل تحميل الفيديو');
    } else if (widget.text != null && widget.text!.trim().isNotEmpty) {
      content = Text(
        widget.text!,
        style: TextStyle(
          color: widget.isUser ? Colors.white : Colors.black87,
          fontSize: 16,
        ),
      );
    } else if (widget.fileUrl != null) {
      // حالة وجود ملف لكن نوعه غير معروف، عرض أيقونة مرفق مع رابط للملف
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.attach_file, color: Colors.grey),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'ملف مرفق',
              style: TextStyle(color: widget.isUser ? Colors.white70 : Colors.black54),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
    } else {
      content = const Text('رسالة فارغة');
    }

    return Align(
      alignment: widget.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 300),
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: widget.isUser ?widget.isRead??false?Colors.green : Colors.blueAccent : Colors.grey.shade300,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(2, 2),
            ),
          ],
        ),
        child: content,
      ),
    );
  }
}

