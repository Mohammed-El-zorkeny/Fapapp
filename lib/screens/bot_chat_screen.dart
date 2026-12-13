import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../services/bot_chat_service.dart';
import '../utils/app_colors.dart';

/// The management assistant: the manager asks about the ERP data in his own words and reads the answer.
/// Only users the server allows get past the first check, and they must give the assistant's PIN once.
class BotChatScreen extends StatefulWidget {
  const BotChatScreen({super.key});

  @override
  State<BotChatScreen> createState() => _BotChatScreenState();
}

enum _Stage { checking, blocked, pin, ready }

/// A report file (PDF or Excel) the assistant made for an answer. [path] is its download address under the
/// assistant's service; the address itself is the key, and it stops working after a few days.
class _ChatFile {
  final String name;
  final String kind; // pdf | excel
  final int size; // bytes
  final String path;

  const _ChatFile({
    required this.name,
    required this.kind,
    required this.size,
    required this.path,
  });

  static List<_ChatFile> listFrom(dynamic value) {
    if (value is! List) return const [];
    final files = <_ChatFile>[];
    for (final item in value) {
      if (item is! Map) continue;
      final path = (item['path'] ?? '').toString();
      if (!RegExp(r'^file/[0-9a-f]{48}$').hasMatch(path)) continue;
      final size = item['size'];
      files.add(
        _ChatFile(
          name: (item['name'] ?? '').toString(),
          kind: (item['kind'] ?? '').toString(),
          size: size is num ? size.round() : 0,
          path: path,
        ),
      );
    }
    return files;
  }
}

class _ChatMessage {
  final bool mine;
  String text;
  bool waiting;
  bool failed = false;
  int? seconds;
  List<_ChatFile> files = const [];

  _ChatMessage({required this.mine, this.text = '', this.waiting = false});
}

class _BotChatScreenState extends State<BotChatScreen> {
  // A sample that contains _namePlace is not sent at once: it is put in the input box for the name to be typed.
  static const String _namePlace = '(اسم العميل)';
  static const List<String> _dailySamples = [
    'كم مبيعات اليوم؟ وكم كانت أمس؟',
    'مَن أكثر عشرة عملاء مديونية؟',
    'اعرض كشف حساب العميل (اسم العميل) عن هذا الشهر.',
    'ما الفواتير التي لم تخرج للتسليم بعد؟',
    'ما أكثر عشرة أصناف مبيعاً هذا الشهر وكم ربحها؟',
    'كم التحصيل هذا الأسبوع ومن أي عملاء؟',
    'ما أرصدة الخزائن الآن؟',
    'ما الأصناف التي رصيدها صفر وعليها طلبات؟',
    'قارن مبيعات هذا الشهر بمبيعات الشهر الماضي.',
    'ما مصروفات هذا الشهر مفصّلة؟',
  ];
  static const List<String> _fileSamples = [
    'أرسل لي تقرير مديونيات العملاء ملف PDF.',
    'أريد ملف إكسل بفواتير مبيعات هذا الشهر.',
    'أرسل لي كشف حساب العميل (اسم العميل) عن هذا الشهر ملف PDF.',
    'أريد ملف إكسل بأرصدة المخزون للأصناف التي رصيدها أقل من حد الطلب.',
  ];
  static const List<String> _auditSamples = [
    'راجع الحسابات وأخبرني بالمشاكل الموجودة.',
    'هل ميزان المراجعة متزن؟ اعرض ملخصه.',
    'ما المستندات المعتمدة التي لم تُرحَّل إلى الحسابات؟',
    'ما الخزائن التي يختلف رصيدها بين الخزينة والحسابات ولماذا؟',
    'مَن العملاء الذين يختلف رصيدهم بين كشف المبيعات والحسابات؟',
    'قارن كشف حساب العميل (اسم العميل) بين المبيعات والحسابات.',
    'ما سندات القبض التي تنتظر الاعتماد؟',
    'اعرض قائمة الدخل عن الشهر الماضي.',
  ];
  static const Duration _pollEvery = Duration(seconds: 2);
  static const Duration _giveUpAfter = Duration(seconds: 200);

  final BotChatService _service = BotChatService();
  final TextEditingController _question = TextEditingController();
  final TextEditingController _pin = TextEditingController();
  final FocusNode _questionFocus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final List<_ChatMessage> _messages = [];

  _Stage _stage = _Stage.checking;
  String _notice = '';
  bool _busy = false;
  bool _canRetry = false;
  int _maxLength = 400;
  String _conversationId = _newConversationId();

  static String _newConversationId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }

  @override
  void initState() {
    super.initState();
    _checkAccess();
  }

  @override
  void dispose() {
    _question.dispose();
    _questionFocus.dispose();
    _pin.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Access
  // ---------------------------------------------------------------------------------------------------------------
  Future<void> _checkAccess() async {
    setState(() {
      _stage = _Stage.checking;
      _notice = '';
    });
    final reply = await _service.access(pin: await _service.savedPin());
    if (!mounted) return;
    _applyAccess(reply);
  }

  void _applyAccess(BotChatReply reply) {
    if (reply.ok) {
      final length = reply.data['maxQuestionLength'];
      setState(() {
        if (length is int && length > 0) _maxLength = length;
        _canRetry = false;
        if (reply.data['allowed'] != true) {
          _stage = _Stage.blocked;
          _notice = 'هذه الخدمة غير متاحة لهذا الحساب.';
        } else if (reply.data['pinAccepted'] == true) {
          _stage = _Stage.ready;
          _notice = '';
        } else {
          _stage = _Stage.pin;
          _notice = '';
        }
      });
      return;
    }
    switch (reply.code) {
      case 'PIN_WRONG':
      case 'PIN_REQUIRED':
      case 'PIN_LOCKED':
        // the saved PIN no longer works: ask for it again
        _service.forgetPin();
        setState(() {
          _stage = _Stage.pin;
          _notice = reply.message;
        });
        break;
      default:
        setState(() {
          _stage = _Stage.blocked;
          _notice = reply.message;
          _canRetry = reply.code == null; // the server was not reached
        });
    }
  }

  Future<void> _submitPin() async {
    final pin = _pin.text.trim();
    if (pin.length != 6 || _busy) return;
    setState(() {
      _busy = true;
      _notice = '';
    });
    final reply = await _service.enterPin(pin);
    if (!mounted) return;
    setState(() => _busy = false);
    _pin.clear();
    if (!reply.ok && reply.code == null) {
      setState(() => _notice = reply.message);
      return;
    }
    _applyAccess(reply);
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Asking
  // ---------------------------------------------------------------------------------------------------------------
  void _useSample(String sample) {
    final at = sample.indexOf(_namePlace);
    if (at < 0) {
      _send(sample);
      return;
    }
    // the question waits in the input box, with the cursor where the name goes
    _question.value = TextEditingValue(
      text: sample.replaceFirst(_namePlace, ''),
      selection: TextSelection.collapsed(offset: at),
    );
    _questionFocus.requestFocus();
  }

  Future<void> _send([String? preset]) async {
    final question = (preset ?? _question.text).trim();
    if (question.isEmpty || _busy) return;
    final reply = _ChatMessage(mine: false, waiting: true);
    setState(() {
      _busy = true;
      _messages.add(_ChatMessage(mine: true, text: question));
      _messages.add(reply);
      _question.clear();
    });
    _scrollToEnd();

    final asked = await _service.ask(question, _conversationId);
    if (!mounted) return;
    if (!asked.ok) {
      _finish(reply, asked.message, failed: true);
      if (asked.code != null && asked.code!.startsWith('PIN_')) {
        _applyAccess(asked);
      }
      return;
    }

    final id = asked.data['id'];
    final deadline = DateTime.now().add(_giveUpAfter);
    while (mounted && DateTime.now().isBefore(deadline)) {
      await Future.delayed(_pollEvery);
      if (!mounted) return;
      final answer = await _service.answer(id as Object);
      if (!mounted) return;
      if (!answer.ok) {
        if (answer.code == null) continue; // a network hiccup: keep waiting
        _finish(reply, answer.message, failed: true);
        return;
      }
      final state = answer.data['state'];
      if (state == 'done' || state == 'failed') {
        final seconds = answer.data['seconds'];
        _finish(
          reply,
          (answer.data['answer'] ?? '').toString(),
          failed: state == 'failed',
          seconds: seconds is num ? seconds.round() : null,
          files: _ChatFile.listFrom(answer.data['files']),
        );
        return;
      }
    }
    if (mounted) {
      _finish(
        reply,
        'لم تصل الإجابة في الوقت المتوقع. يُرجى المحاولة مرة أخرى.',
        failed: true,
      );
    }
  }

  void _finish(
    _ChatMessage message,
    String text, {
    bool failed = false,
    int? seconds,
    List<_ChatFile> files = const [],
  }) {
    setState(() {
      message.text = text.isEmpty ? 'لم تصل إجابة.' : text;
      message.waiting = false;
      message.failed = failed;
      message.seconds = seconds;
      message.files = files;
      _busy = false;
    });
    _scrollToEnd();
  }

  /// Opens a report file outside the app: the phone's browser downloads it and offers to open it.
  Future<void> _openFile(_ChatFile file) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('${ApiService.baseUrl}/bot/${file.path}'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text('تعذّر فتح الملف.', style: GoogleFonts.cairo()),
        ),
      );
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _newConversation() {
    if (_busy) return;
    setState(() {
      _messages.clear();
      _conversationId = _newConversationId();
    });
  }

  // ---------------------------------------------------------------------------------------------------------------
  // Screen
  // ---------------------------------------------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.textDark,
          elevation: 0.5,
          title: Text(
            'المساعد',
            style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          actions: [
            if (_stage == _Stage.ready && _messages.isNotEmpty)
              IconButton(
                tooltip: 'محادثة جديدة',
                onPressed: _busy ? null : _newConversation,
                icon: const Icon(Icons.add_comment_outlined),
              ),
          ],
        ),
        body: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    switch (_stage) {
      case _Stage.checking:
        return const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      case _Stage.blocked:
        return _buildBlocked();
      case _Stage.pin:
        return _buildPin();
      case _Stage.ready:
        return Column(
          children: [
            Expanded(
              child: _messages.isEmpty ? _buildWelcome() : _buildMessages(),
            ),
            _buildInput(),
          ],
        );
    }
  }

  Widget _buildBlocked() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline_rounded, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              _notice,
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(fontSize: 15, color: AppColors.textMedium),
            ),
            if (_canRetry) ...[
              const SizedBox(height: 16),
              TextButton(
                onPressed: _checkAccess,
                child: Text(
                  'إعادة المحاولة',
                  style: GoogleFonts.cairo(
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPin() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.password_rounded, size: 52, color: AppColors.primary),
            const SizedBox(height: 16),
            Text(
              'الرقم السري للمساعد',
              style: GoogleFonts.cairo(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'يُرجى إدخال الرقم السري المكوَّن من ستة أرقام.',
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(fontSize: 13, color: AppColors.textLight),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 220,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: TextField(
                  controller: _pin,
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: const TextStyle(fontSize: 24, letterSpacing: 8),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submitPin(),
                  decoration: InputDecoration(
                    counterText: '',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                    ),
                  ),
                ),
              ),
            ),
            if (_notice.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                _notice,
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(fontSize: 13, color: AppColors.error),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: 220,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: _pin.text.length == 6 && !_busy ? _submitPin : null,
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'دخول',
                        style: GoogleFonts.cairo(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcome() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 16),
      child: Column(
        children: [
          const Icon(Icons.auto_awesome_rounded, size: 44, color: AppColors.primary),
          const SizedBox(height: 12),
          Text(
            'اسأل عن بيانات النظام',
            style: GoogleFonts.cairo(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'المبيعات، التحصيل، المخزون، العملاء، التسليم، المشتريات، ومراجعة الحسابات.',
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(fontSize: 13, color: AppColors.textLight),
          ),
          const SizedBox(height: 20),
          _buildSampleGroup('مراجعة الحسابات', Icons.fact_check_outlined, _auditSamples),
          const SizedBox(height: 10),
          _buildSampleGroup('أسئلة يومية', Icons.insights_rounded, _dailySamples),
          const SizedBox(height: 10),
          _buildSampleGroup('تقارير وملفات', Icons.description_outlined, _fileSamples),
        ],
      ),
    );
  }

  Widget _buildSampleGroup(String title, IconData icon, List<String> samples) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 8),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                title,
                style: GoogleFonts.cairo(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textDark,
                ),
              ),
            ],
          ),
        ),
        for (final sample in samples)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _useSample(sample),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  sample,
                  style: GoogleFonts.cairo(fontSize: 14, color: AppColors.textMedium),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMessages() {
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
      itemCount: _messages.length,
      itemBuilder: (context, index) => _buildBubble(_messages[index]),
    );
  }

  Widget _buildBubble(_ChatMessage message) {
    final mine = message.mine;
    final Widget content;
    if (message.waiting) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Text(
            'جارٍ قراءة البيانات…',
            style: GoogleFonts.cairo(fontSize: 13, color: AppColors.textLight),
          ),
        ],
      );
    } else if (mine) {
      content = Text(
        message.text,
        style: GoogleFonts.cairo(fontSize: 14, color: Colors.white, height: 1.5),
      );
    } else {
      content = _AnswerText(
        text: message.text,
        color: message.failed ? AppColors.error : AppColors.textDark,
      );
    }
    return Align(
      // in a right-to-left screen "start" is the right side: the manager's own messages
      alignment: mine ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: GestureDetector(
        onLongPress: message.waiting || message.text.isEmpty
            ? null
            : () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: message.text));
                messenger.showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 2),
                    content: Text('تم نسخ النص', style: GoogleFonts.cairo()),
                  ),
                );
              },
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * (mine ? 0.8 : 0.92),
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: mine ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: mine ? null : Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              content,
              if (!mine && !message.waiting)
                for (final file in message.files) _buildFileButton(file),
              if (!mine && !message.waiting && message.seconds != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${message.seconds} ث',
                    style: GoogleFonts.cairo(fontSize: 10, color: AppColors.textLight),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFileButton(_ChatFile file) {
    final pdf = file.kind == 'pdf';
    final color = pdf ? const Color(0xFFD71920) : const Color(0xFF1D7044);
    final size = file.size >= 1048576
        ? '${(file.size / 1048576).toStringAsFixed(1)} م.ب'
        : '${(file.size / 1024).ceil()} ك.ب';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openFile(file),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Icon(
                  pdf ? Icons.picture_as_pdf_rounded : Icons.table_chart_rounded,
                  color: color,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        file.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textDark,
                          height: 1.4,
                        ),
                      ),
                      Text(
                        '${pdf ? 'ملف PDF' : 'ملف إكسل'} · $size',
                        style: GoogleFonts.cairo(fontSize: 11, color: AppColors.textLight),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.download_rounded, color: color, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _question,
              focusNode: _questionFocus,
              minLines: 1,
              maxLines: 4,
              maxLength: _maxLength,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              style: GoogleFonts.cairo(fontSize: 14),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'اكتب سؤالك…',
                hintStyle: GoogleFonts.cairo(fontSize: 14, color: AppColors.textLight),
                filled: true,
                fillColor: AppColors.surfaceLight,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: _busy ? Colors.grey.shade400 : AppColors.primary,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _busy ? null : _send,
              child: const Padding(
                padding: EdgeInsets.all(11),
                child: Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 22),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows an answer of the assistant: plain lines, list lines ("- name: value") and **bold** parts.
/// A table, if the assistant still writes one, is shown as list lines so that it fits a phone.
class _AnswerText extends StatelessWidget {
  final String text;
  final Color color;

  const _AnswerText({required this.text, required this.color});

  static final RegExp _tableRule = RegExp(r'^\s*\|?[\s:|-]*-[\s:|-]*\|?\s*$');
  static final RegExp _bullet = RegExp(r'^\s*[-•*]\s+');
  static final RegExp _heading = RegExp(r'^\s*#+\s*');

  List<InlineSpan> _spans(String line, TextStyle style) {
    final parts = line.split('**');
    return [
      for (var i = 0; i < parts.length; i++)
        if (parts[i].isNotEmpty)
          TextSpan(
            text: parts[i],
            style: i.isOdd ? style.copyWith(fontWeight: FontWeight.bold) : style,
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.cairo(fontSize: 14, color: color, height: 1.6);
    final children = <Widget>[];
    for (final raw in text.split('\n')) {
      var line = raw.trimRight();
      if (line.trim().isEmpty) {
        children.add(const SizedBox(height: 6));
        continue;
      }
      var listLine = false;
      var bold = false;
      if (line.trimLeft().startsWith('|')) {
        if (_tableRule.hasMatch(line)) continue; // the rule under a table's header
        final cells = line
            .split('|')
            .map((cell) => cell.trim())
            .where((cell) => cell.isNotEmpty)
            .toList();
        line = cells.join('  |  ');
        listLine = true;
      } else if (_bullet.hasMatch(line)) {
        line = line.replaceFirst(_bullet, '');
        listLine = true;
      } else if (_heading.hasMatch(line)) {
        line = line.replaceFirst(_heading, '');
        bold = true;
      }
      final lineStyle = bold ? style.copyWith(fontWeight: FontWeight.bold) : style;
      final body = Text.rich(TextSpan(children: _spans(line, lineStyle)));
      if (!listLine) {
        children.add(body);
        continue;
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(top: 9, end: 8),
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }
}
