import 'package:dash_chat_2/dash_chat_2.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gemini/flutter_gemini.dart';

// Limited-domain AI Question-Answering System
// This Flutter app is intentionally restricted to questions about
// Computer Science and Artificial Intelligence topics. It uses the
// Gemini API (via `flutter_gemini`) as the backend for answering
// relevant questions. Unrelated queries are answered with a short
// canned message explaining the domain restriction. This makes the
// project suitable for an "Introduction to AI" assignment where the
// assistant must remain within a defined topic scope.

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final Gemini gemini = Gemini.instance;

  List<ChatMessage> messages = [];

  ChatUser currentUser = ChatUser(id: "0", firstName: "Zat");
  ChatUser geminiUser = ChatUser(id: "1", firstName: "Gemini ");
  // A few sample questions to show as tappable quick-actions for demos
  final List<String> sampleQuestions = [
    'What is AI?',
    'What is Machine Learning?',
    'Who is Alan Turing?'
  ];

  @override
  void initState() {
    super.initState();
    // Show a short welcome message when the app starts
    messages = [
      ChatMessage(
          user: geminiUser,
          createdAt: DateTime.now(),
          text:
              'Welcome! Ask me questions about Computer Science or Artificial Intelligence.'),
      ...messages
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Zafi's Bot"),
        centerTitle: true,
      ),
      body: _buildUI(),
    );
  }

  Widget _buildUI() {
    // Build UI with a small set of sample question buttons above the chat
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Try a sample question:',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0),
          child: Wrap(
            spacing: 8.0,
            runSpacing: 6.0,
            children: sampleQuestions
                .map((q) => OutlinedButton(
                      onPressed: () {
                        // Simulate sending a user message when a sample is tapped
                        final ChatMessage sampleMsg = ChatMessage(
                            text: q,
                            user: currentUser,
                            createdAt: DateTime.now());
                        _onSend(sampleMsg);
                      },
                      child: Text(q),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 8.0),
        Expanded(
          child: DashChat(
              currentUser: currentUser, onSend: _onSend, messages: messages),
        ),
      ],
    );
  }

  // Simple keyword-based relevance check to keep the assistant inside
  // the Computer Science / AI domain. This is intentionally conservative
  // for an assignment: if no keyword matches, the question will be
  // rejected with a short, instructive reply.
  bool _isRelevantQuestion(String text) {
    if (text.trim().isEmpty) return false;
    final t = text.toLowerCase();
    final keywords = [
      'ai',
      'artificial',
      'machine',
      'learning',
      'ml',
      'neural',
      'deep',
      'algorithm',
      'algorithms',
      'data',
      'dataset',
      'programming',
      'computer',
      'turing',
      'alan',
      'nlp',
      'vision',
      'robot',
      'model',
      'training',
      'inference',
      'statistics'
    ];
    for (final k in keywords) {
      if (t.contains(k)) return true;
    }
    return false;
  }

  void _onSend(ChatMessage chatMessage) {
    setState(() {
      messages = [chatMessage, ...messages];
    });
    final userText = chatMessage.text.trim();
    // If the question is out of domain, reply with a short canned message
    if (!_isRelevantQuestion(userText)) {
      final ChatMessage reply = ChatMessage(
          user: geminiUser,
          createdAt: DateTime.now(),
          text: 'I can only answer questions about Computer Science.');
      setState(() {
        messages = [reply, ...messages];
      });
      return;
    }
    try {
      String questions = chatMessage.text;
      // streamGenerateContent is deprecated in the package but still available
      // ignore: deprecated_member_use
      gemini.streamGenerateContent(questions).listen((event) {
        // Helper: convert a part object to a plain string. The package's
        // part objects may be typed (TextPart, etc.); avoid printing
        // Instance of 'TextPart' by extracting likely fields.
        String partToString(dynamic part) {
          if (part == null) return '';
          try {
            // Common field names used in models
            if (part is String) return part;
            if (part is Map) {
              return (part['text'] ?? part['value'] ?? part['content'] ?? '')
                  .toString();
            }
            // Try reflection-like access via properties
            final textField = (part as dynamic).text;
            if (textField != null) return textField.toString();
          } catch (_) {}
          try {
            final valueField = (part as dynamic).value;
            if (valueField != null) return valueField.toString();
          } catch (_) {}
          try {
            final contentField = (part as dynamic).content;
            if (contentField != null) return contentField.toString();
          } catch (_) {}
          // Fallback to toString() if nothing else
          return part.toString();
        }

        final partsList =
            (event.content?.parts ?? []).map((p) => partToString(p)).toList();

        // Build response preserving newlines and avoiding double spaces.
        String buildResponse(List<String> parts) {
          String out = '';
          for (var p in parts) {
            var part = p.trim();
            if (part.isEmpty) continue;
            if (out.isEmpty) {
              out = part;
            } else {
              // If previous ends with newline or current starts with newline,
              // concatenate directly to preserve line breaks.
              if (out.endsWith('\n') || part.startsWith('\n')) {
                out = '$out$part';
              } else {
                // Otherwise add a single space between parts.
                out = '$out $part';
              }
            }
          }
          return out.trim();
        }

        String stripMarkdown(String s) {
          if (s.isEmpty) return s;
          var out = s;
          // Remove bold/italic markers **text**, *text*, __text__ etc.
          out = out.replaceAll(RegExp(r"\*\*(.*?)\*\*"), r"$1");
          out = out.replaceAll(RegExp(r"\*(.*?)\*"), r"$1");
          out = out.replaceAll(RegExp(r"__(.*?)__"), r"$1");
          out = out.replaceAll(RegExp(r"_(.*?)_"), r"$1");

          // Headings: remove leading #s and add a newline after
          out = out.replaceAllMapped(
              RegExp(r"^#{1,6}\s*(.*)", multiLine: true), (m) => '${m[1]}\n');

          // Code fences ``` - use replaceAllMapped to extract inner content
          out = out.replaceAllMapped(
              RegExp(r"```([\s\S]*?)```"), (m) => m[1] ?? '');

          // Inline code `code`
          out = out.replaceAll(RegExp(r"`([^`]*)`"), r"$1");

          // Remove images ![alt](url) and links [text](url) -> keep text
          out = out.replaceAllMapped(
              RegExp(r"!\[(.*?)\]\((.*?)\)"), (m) => m[1] ?? '');
          out = out.replaceAllMapped(
              RegExp(r"\[(.*?)\]\((.*?)\)"), (m) => m[1] ?? '');

          // Remove reference-style links: [text][1]
          out = out.replaceAll(RegExp(r"\[(.*?)\]\[\d+\]"), r"$1");

          // Remove HTML tags
          out = out.replaceAll(RegExp(r"<[^>]+>"), '');

          // Remove list markers (-, *, 1.) at line starts
          out = out.replaceAllMapped(
              RegExp(r"^\s*[-*+]\s+", multiLine: true), (m) => '');
          out = out.replaceAllMapped(
              RegExp(r"^\s*\d+\.\s+", multiLine: true), (m) => '');

          // Remove blockquote markers '>' at line starts
          out = out.replaceAllMapped(
              RegExp(r"^\s*>\s?", multiLine: true), (m) => '');

          // Remove common horizontal rules
          out = out.replaceAll(
              RegExp(r"^-{3,}|\*{3,}|_{3,}", multiLine: true), '');

          // Remove leftover angle brackets and excessive punctuation
          out = out.replaceAll(RegExp(r"<([^>]*)>"), r"$1");
          out = out.replaceAll(RegExp(r"\|\|"), '');

          // Trim repeated blank lines to max two
          out = out.replaceAll(RegExp(r"\n{3,}"), '\n\n');
          // Collapse excessive whitespace
          out = out.replaceAll(RegExp(r"[ \t]{2,}"), ' ');
          // Remove leftover $1, $2 placeholders often introduced by regex replacements
          out = out.replaceAll(RegExp(r"\$\d+"), '');

          // Remove standalone asterisks used as bullets or orphaned markers
          out = out.replaceAll(RegExp(r"^\s*\*\s*", multiLine: true), '');
          // Remove any standalone asterisk surrounded by whitespace or line boundaries
          out = out.replaceAllMapped(
              RegExp(r"(^|\s)\*(\s| |$)", multiLine: true),
              (m) => '${m[1]}${m[2] ?? ''}');

          // Remove stray single quotes that are isolated on a line or surrounded by whitespace
          out = out.replaceAllMapped(RegExp(r"(^|\s)'(\s|$)", multiLine: true),
              (m) => '${m[1]}${m[2]}');
          return out.trim();
        }

        final String responseText = stripMarkdown(buildResponse(partsList));

        if (messages.isNotEmpty && messages.first.user == geminiUser) {
          // Append to the latest Gemini message
          final ChatMessage existing = messages.removeAt(0);
          final ChatMessage updated = ChatMessage(
            user: existing.user,
            createdAt: existing.createdAt,
            text: (existing.text) + responseText,
          );
          setState(() {
            messages = [updated, ...messages];
          });
        } else {
          // Create a new message from Gemini
          final ChatMessage message = ChatMessage(
              user: geminiUser, createdAt: DateTime.now(), text: responseText);
          setState(() {
            messages = [message, ...messages];
          });
        }
      });
    } catch (e) {
      // Use debugPrint to avoid analyzer 'avoid_print' lint
      debugPrint(e.toString());
    }
  }
}
