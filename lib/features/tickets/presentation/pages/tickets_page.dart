import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/services/socket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/ticket_entity.dart';
import '../../domain/usecases/create_support_ticket_usecase.dart';
import '../../domain/usecases/get_ticket_messages_usecase.dart';
import '../../domain/usecases/get_tickets_usecase.dart';
import '../../domain/usecases/reply_ticket_usecase.dart';
import '../bloc/tickets_bloc.dart';
import '../bloc/tickets_event.dart';
import '../bloc/tickets_state.dart';

class TicketsPage extends StatelessWidget {
  const TicketsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TicketsBloc>(
      create: (ctx) => TicketsBloc(
        getTicketsUseCase: ctx.read<GetTicketsUseCase>(),
        createSupportTicketUseCase: ctx.read<CreateSupportTicketUseCase>(),
        getTicketMessagesUseCase: ctx.read<GetTicketMessagesUseCase>(),
        replyTicketUseCase: ctx.read<ReplyTicketUseCase>(),
      )..add(const LoadTicketsEvent(page: 1, limit: 10)),
      child: const _TicketsView(),
    );
  }
}

class _TicketsView extends StatefulWidget {
  const _TicketsView();

  @override
  State<_TicketsView> createState() => _TicketsViewState();
}

class _TicketsViewState extends State<_TicketsView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 160) {
      context.read<TicketsBloc>().add(const LoadMoreTicketsEvent());
    }
  }

  void _showNewTicketBottomSheet(BuildContext context) {
    final bloc = context.read<TicketsBloc>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return BlocProvider<TicketsBloc>.value(
          value: bloc,
          child: const _NewTicketBottomSheet(),
        );
      },
    );
  }

  void _openTicketChatSheet(BuildContext context, TicketEntity ticket) {
    final bloc = context.read<TicketsBloc>();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return BlocProvider<TicketsBloc>.value(
          value: bloc,
          child: _CustomerTicketChatBottomSheet(initialTicket: ticket),
        );
      },
    ).whenComplete(() {
      if (!mounted) return;
      bloc.add(const LoadTicketsEvent(page: 1, limit: 10));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(
          'My Tickets',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        ),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: BlocConsumer<TicketsBloc, TicketsState>(
        listenWhen: (previous, current) =>
            (current.submitSuccessMessage != null &&
                previous.submitSuccessMessage !=
                    current.submitSuccessMessage) ||
            (current.errorMessage != null &&
                previous.errorMessage != current.errorMessage),
        listener: (context, state) {
          if (state.submitSuccessMessage != null) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.submitSuccessMessage!),
                backgroundColor: AppColors.secondary,
                behavior: SnackBarBehavior.floating,
              ),
            );
          } else if (state.errorMessage != null) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: AppColors.error,
                behavior: SnackBarBehavior.floating,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state.isLoading && state.tickets.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          return Stack(
            children: [
              RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () async {
                  context.read<TicketsBloc>().add(
                    const LoadTicketsEvent(page: 1, limit: 10),
                  );
                },
                child: state.tickets.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(24),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.16,
                          ),
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(22),
                              decoration: const BoxDecoration(
                                color: AppColors.primaryLight,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.confirmation_number_outlined,
                                size: 48,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'No Support Tickets Found',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimaryLight,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Tap "New Ticket" below if you need help with a booking or payment.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textSecondaryLight,
                              height: 1.4,
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                        itemCount:
                            state.tickets.length +
                            (state.isLoadingMore ? 1 : 0),
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          if (index >= state.tickets.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: AppColors.primary,
                                  strokeWidth: 2.5,
                                ),
                              ),
                            );
                          }
                          return _buildTicketCard(
                            context,
                            ticket: state.tickets[index],
                          );
                        },
                      ),
              ),
              if (state.isSubmitting)
                Container(
                  color: Colors.black.withValues(alpha: 0.2),
                  child: const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showNewTicketBottomSheet(context),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'New Ticket',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    final lower = status.trim().toLowerCase();
    if (lower == 'resolved' || lower == 'closed') {
      return AppColors.secondary;
    }
    if (lower == 'in_progress' || lower == 'in progress') {
      return AppColors.primary;
    }
    return Colors.orange.shade700;
  }

  Color _priorityColor(String priority) {
    switch (priority.trim().toLowerCase()) {
      case 'urgent':
        return const Color(0xFF9333EA);
      case 'high':
        return AppColors.error;
      case 'normal':
      case 'low':
        return AppColors.secondary;
      default:
        return AppColors.primary;
    }
  }

  Widget _buildTicketCard(
    BuildContext context, {
    required TicketEntity ticket,
  }) {
    final normalizedStatus = ticket.status.trim().toLowerCase();
    final bool isResolved =
        normalizedStatus == 'resolved' || normalizedStatus == 'closed';
    final bool isInProgress =
        normalizedStatus == 'in_progress' || normalizedStatus == 'in progress';

    final Color statusColor = _statusColor(ticket.status);
    final Color statusBg = isResolved
        ? AppColors.lightGreen
        : (isInProgress
              ? AppColors.primary.withValues(alpha: 0.12)
              : Colors.orange.shade50);

    final priorityColor = _priorityColor(ticket.priority);
    final dateStr = DateFormat(
      'dd MMM yyyy, hh:mm a',
    ).format(ticket.createdAt.toLocal());

    return Container(
      decoration: BoxDecoration(
        color: priorityColor,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Container(
        margin: const EdgeInsets.only(left: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(13),
            bottomLeft: Radius.circular(13),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
          ),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.65)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openTicketChatSheet(context, ticket),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(13),
              bottomLeft: Radius.circular(13),
              topRight: Radius.circular(18),
              bottomRight: Radius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.border.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Text(
                          ticket.ticketNumber,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            ticket.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDark,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              ticket.status,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    ticket.subject,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.1,
                    ),
                  ),
                  if (ticket.message.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      ticket.message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Divider(
                    height: 1,
                    color: AppColors.border.withValues(alpha: 0.55),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 13,
                        color: AppColors.hint,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        dateStr,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.hint,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (ticket.bookingId != null &&
                          ticket.bookingId!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            ticket.bookingId!,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: priorityColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: priorityColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              ticket.priority,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: priorityColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomerTicketCategory {
  final String label;
  final IconData icon;

  const _CustomerTicketCategory(this.label, this.icon);
}

class _NewTicketBottomSheet extends StatefulWidget {
  const _NewTicketBottomSheet();

  @override
  State<_NewTicketBottomSheet> createState() => _NewTicketBottomSheetState();
}

class _NewTicketBottomSheetState extends State<_NewTicketBottomSheet> {
  static const List<_CustomerTicketCategory> _categories = [
    _CustomerTicketCategory(
      'Payment & Billing',
      Icons.account_balance_wallet_rounded,
    ),
    _CustomerTicketCategory('Ride / Booking', Icons.directions_car_rounded),
    _CustomerTicketCategory('Driver Support', Icons.support_agent_rounded),
    _CustomerTicketCategory('App Issue', Icons.bug_report_rounded),
    _CustomerTicketCategory('Safety', Icons.shield_rounded),
    _CustomerTicketCategory('Other', Icons.help_outline_rounded),
  ];

  static const List<String> _priorities = ['Normal', 'High', 'Urgent'];

  String _selectedCategory = 'Payment & Billing';
  String _selectedPriority = 'Normal';
  final TextEditingController _bookingIdController = TextEditingController();
  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  String? _subjectError;
  String? _messageError;
  String? _apiError;

  @override
  void dispose() {
    _bookingIdController.dispose();
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    final subject = _subjectController.text.trim();
    final message = _messageController.text.trim();
    final bookingId = _bookingIdController.text.trim();

    setState(() {
      _subjectError = subject.isEmpty ? 'Please enter a subject' : null;
      _messageError = message.isEmpty ? 'Please enter your message' : null;
      _apiError = null;
    });
    if (_subjectError != null || _messageError != null) return;

    context.read<TicketsBloc>().add(
      CreateSupportTicketEvent(
        category: _selectedCategory,
        subject: subject,
        message: message,
        bookingId: bookingId.isEmpty ? null : bookingId,
        priority: _selectedPriority,
      ),
    );
  }

  Color _priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'normal':
        return AppColors.secondary;
      case 'high':
        return AppColors.error;
      case 'urgent':
        return const Color(0xFF9333EA);
      default:
        return AppColors.primary;
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData prefixIcon,
    String? errorText,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13.5),
      errorText: errorText,
      prefixIcon: Icon(prefixIcon, color: AppColors.primary, size: 20),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: AppColors.border.withValues(alpha: 0.85)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error),
      ),
    );
  }

  Widget _buildLabel(String text, {bool required = false, String? badge}) {
    return Row(
      children: [
        Text(
          text,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (required)
          const Text(
            ' *',
            style: TextStyle(
              color: AppColors.error,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        if (badge != null) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badge,
              style: const TextStyle(
                color: AppColors.hint,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TicketsBloc, TicketsState>(
      listenWhen: (previous, current) =>
          (current.submitSuccessMessage != null &&
              previous.submitSuccessMessage != current.submitSuccessMessage) ||
          (current.errorMessage != null &&
              previous.errorMessage != current.errorMessage),
      listener: (context, state) {
        if (state.submitSuccessMessage != null) {
          Navigator.of(context).pop();
        } else if (state.errorMessage != null) {
          setState(() {
            _apiError = state.errorMessage;
          });
        }
      },
      builder: (context, state) {
        final isSubmitting = state.isSubmitting;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 10,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primaryLight,
                        AppColors.primaryLight.withValues(alpha: 0.45),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.3),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.support_agent_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Raise Support Ticket',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Share your issue and our team will help right away.',
                              style: TextStyle(
                                color: AppColors.hint,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                _buildLabel('Category', required: true),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((cat) {
                    final isSelected = _selectedCategory == cat.label;
                    return InkWell(
                      onTap: () =>
                          setState(() => _selectedCategory = cat.label),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border.withValues(alpha: 0.9),
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.25,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              cat.icon,
                              size: 15,
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              cat.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Booking ID', badge: 'Optional'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _bookingIdController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: _inputDecoration(
                              hint: 'e.g. BKG-123456',
                              prefixIcon: Icons.confirmation_number_outlined,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLabel('Priority', required: true),
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedPriority,
                            isExpanded: true,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: AppColors.textSecondary,
                            ),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: AppColors.background,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide(
                                  color: AppColors.border.withValues(
                                    alpha: 0.85,
                                  ),
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppColors.primary,
                                  width: 1.5,
                                ),
                              ),
                            ),
                            items: _priorities.map((priority) {
                              final color = _priorityColor(priority);
                              return DropdownMenuItem<String>(
                                value: priority,
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: color,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      priority,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _selectedPriority = value);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _buildLabel('Subject', required: true),
                const SizedBox(height: 8),
                TextField(
                  controller: _subjectController,
                  onChanged: (_) {
                    if (_subjectError != null)
                      setState(() => _subjectError = null);
                  },
                  decoration: _inputDecoration(
                    hint: 'e.g. Payment issue on my recent ride',
                    prefixIcon: Icons.subject_rounded,
                    errorText: _subjectError,
                  ),
                ),
                const SizedBox(height: 16),
                _buildLabel('Message', required: true),
                const SizedBox(height: 8),
                TextField(
                  controller: _messageController,
                  maxLines: 4,
                  onChanged: (_) {
                    if (_messageError != null)
                      setState(() => _messageError = null);
                  },
                  decoration: InputDecoration(
                    hintText:
                        'Please describe your issue in detail so we can resolve it quickly...',
                    hintStyle: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 13.5,
                    ),
                    errorText: _messageError,
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.all(14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppColors.border.withValues(alpha: 0.85),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
                if (_apiError != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.error,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _apiError!,
                            style: const TextStyle(
                              color: AppColors.error,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textSecondary,
                            side: BorderSide(
                              color: AppColors.border.withValues(alpha: 0.9),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.32),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: isSubmitting ? null : _handleSubmit,
                          icon: isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                          label: Text(
                            isSubmitting ? 'Submitting...' : 'Submit Ticket',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CustomerTicketChatBottomSheet extends StatefulWidget {
  final TicketEntity initialTicket;

  const _CustomerTicketChatBottomSheet({required this.initialTicket});

  @override
  State<_CustomerTicketChatBottomSheet> createState() =>
      _CustomerTicketChatBottomSheetState();
}

class _CustomerTicketChatBottomSheetState
    extends State<_CustomerTicketChatBottomSheet> {
  final TextEditingController _replyController = TextEditingController();
  final ScrollController _chatScrollController = ScrollController();
  final List<TicketMessageEntity> _socketMessages = [];
  StreamSubscription<dynamic>? _supportMessageSub;
  String? _liveStatus;

  String _resolvedTicketId(TicketEntity ticket) {
    final raw = ticket.ticketNumber.isNotEmpty
        ? ticket.ticketNumber
        : ticket.id;
    return raw.startsWith('#') ? raw.substring(1) : raw;
  }

  @override
  void initState() {
    super.initState();
    final targetId = _resolvedTicketId(widget.initialTicket);
    final bloc = context.read<TicketsBloc>();
    bloc.add(const LoadTicketsEvent(page: 1, limit: 10));
    if (targetId.isNotEmpty) {
      bloc.add(LoadTicketMessagesEvent(ticketId: targetId));
    }

    _supportMessageSub = CustomerSocketService().onSupportNewMessage.listen((
      data,
    ) {
      if (!mounted || data is! Map) return;
      final map = Map<String, dynamic>.from(data);
      final msgTicketId = (map['ticketId'] ?? '').toString().trim();
      final msgMongoId = (map['ticketMongoId'] ?? '').toString().trim();
      final currentTicketNumber = _resolvedTicketId(widget.initialTicket);
      final matches =
          (msgTicketId.isNotEmpty &&
              (currentTicketNumber == msgTicketId ||
                  widget.initialTicket.id == msgTicketId)) ||
          (msgMongoId.isNotEmpty && widget.initialTicket.id == msgMongoId);
      if (!matches) return;

      final incomingStatus = (map['status'] ?? map['ticketStatus'])
          ?.toString()
          .trim();
      if (incomingStatus != null && incomingStatus.isNotEmpty) {
        setState(() => _liveStatus = incomingStatus);
      }
      bloc.add(const LoadTicketsEvent(page: 1, limit: 10));

      final createdRaw = (map['createdAt'] ?? map['timestamp'])?.toString();
      final createdAt = createdRaw != null
          ? (DateTime.tryParse(createdRaw) ?? DateTime.now())
          : DateTime.now();
      final msg = TicketMessageEntity(
        id: (map['_id'] ?? map['id'] ?? createdAt.millisecondsSinceEpoch)
            .toString(),
        ticketId: msgTicketId.isNotEmpty ? msgTicketId : null,
        ticketMongoId: msgMongoId.isNotEmpty ? msgMongoId : null,
        senderRole:
            (map['sender'] ?? map['senderRole'] ?? map['role'] ?? 'admin')
                .toString(),
        senderName: (map['senderName'] ?? '').toString(),
        message: (map['text'] ?? map['message'] ?? map['reply'] ?? '')
            .toString(),
        createdAt: createdAt,
      );

      final alreadyAdded = _socketMessages.any(
        (m) => m.id.isNotEmpty && m.id == msg.id,
      );
      if (!alreadyAdded) {
        setState(() => _socketMessages.add(msg));
        _scrollToBottom();
      }
    });
  }

  @override
  void dispose() {
    _supportMessageSub?.cancel();
    _replyController.dispose();
    _chatScrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScrollController.hasClients) {
        _chatScrollController.animateTo(
          _chatScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendReply(TicketEntity ticket) {
    final text = _replyController.text.trim();
    if (text.isEmpty) return;

    final targetId = _resolvedTicketId(ticket);
    _replyController.clear();
    context.read<TicketsBloc>().add(
      ReplyTicketEvent(ticketId: targetId, message: text),
    );
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TicketsBloc, TicketsState>(
      listener: (context, state) {
        if (!state.isReplying) {
          _scrollToBottom();
        }
      },
      builder: (context, state) {
        TicketEntity ticket = widget.initialTicket;
        for (final t in state.tickets) {
          if (t.id == widget.initialTicket.id ||
              t.ticketNumber == widget.initialTicket.ticketNumber) {
            ticket = t;
            break;
          }
        }

        final initialMsg = ticket.message.trim();
        final hasInitialInReplies =
            initialMsg.isNotEmpty &&
            ticket.replies.any((r) => r.message.trim() == initialMsg);

        final List<TicketMessageEntity> combinedReplies = [...ticket.replies];
        for (final sm in _socketMessages) {
          final exists = combinedReplies.any(
            (r) =>
                (r.id.isNotEmpty && r.id == sm.id) ||
                (r.message == sm.message &&
                    r.senderRole == sm.senderRole &&
                    r.createdAt.difference(sm.createdAt).abs().inSeconds <= 2),
          );
          if (!exists) {
            combinedReplies.add(sm);
          }
        }

        final List<TicketMessageEntity> allMessages = [
          if (initialMsg.isNotEmpty && !hasInitialInReplies)
            TicketMessageEntity(
              id: '${ticket.id}_initial',
              ticketId: _resolvedTicketId(ticket),
              senderRole: 'customer',
              senderName: 'You',
              message: initialMsg,
              createdAt: ticket.createdAt,
            ),
          ...combinedReplies,
        ];

        final effectiveStatus = (_liveStatus != null && _liveStatus!.isNotEmpty)
            ? _liveStatus!
            : ticket.status;
        final normalizedStatus = effectiveStatus.trim().toLowerCase();
        final bool isResolved =
            normalizedStatus == 'resolved' || normalizedStatus == 'closed';
        final Color statusColor = isResolved
            ? AppColors.secondary
            : AppColors.primary;

        return Container(
          height: MediaQuery.of(context).size.height * 0.88,
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: const BoxDecoration(
            color: Color(0xFFF6F7FB),
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(26),
                  ),
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.border.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.support_agent_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ticket.subject,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Text(
                                    ticket.ticketNumber,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.hint,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      effectiveStatus,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (state.isLoadingMessages)
                const LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.primary,
                ),
              Expanded(
                child: ListView.builder(
                  controller: _chatScrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  itemCount:
                      allMessages.length + (combinedReplies.isEmpty ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index >= allMessages.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.border.withValues(alpha: 0.6),
                              ),
                            ),
                            child: const Text(
                              'Support team will reply here soon',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.hint,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final msg = allMessages[index];
                    final isCustomer = msg.isCustomer;
                    final timeStr = DateFormat(
                      'hh:mm a',
                    ).format(msg.createdAt.toLocal());

                    return Align(
                      alignment: isCustomer
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.78,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          gradient: isCustomer
                              ? AppColors.primaryGradient
                              : null,
                          color: isCustomer ? null : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: isCustomer
                              ? null
                              : Border.all(
                                  color: AppColors.border.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                          boxShadow: [
                            BoxShadow(
                              color: isCustomer
                                  ? AppColors.primary.withValues(alpha: 0.22)
                                  : Colors.black.withValues(alpha: 0.03),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isCustomer
                                  ? 'You'
                                  : (msg.senderName.isNotEmpty
                                        ? msg.senderName
                                        : 'Support Team'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: isCustomer
                                    ? Colors.white.withValues(alpha: 0.9)
                                    : AppColors.secondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              msg.message,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: isCustomer
                                    ? Colors.white
                                    : AppColors.textPrimary,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Align(
                              alignment: Alignment.bottomRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    timeStr,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isCustomer
                                          ? Colors.white.withValues(alpha: 0.85)
                                          : AppColors.hint,
                                    ),
                                  ),
                                  if (isCustomer) ...[
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.done_all_rounded,
                                      size: 14,
                                      color: Color(0xFFE0F2FE),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (state.errorMessage != null)
                Container(
                  width: double.infinity,
                  color: AppColors.error.withValues(alpha: 0.1),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: AppColors.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.errorMessage!,
                          style: const TextStyle(
                            color: AppColors.error,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(
                      color: AppColors.border.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _replyController,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendReply(ticket),
                          decoration: InputDecoration(
                            hintText: 'Type a message...',
                            hintStyle: TextStyle(
                              color: Colors.grey.shade400,
                              fontSize: 14,
                            ),
                            filled: true,
                            fillColor: AppColors.background,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: AppColors.border.withValues(alpha: 0.7),
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: AppColors.border.withValues(alpha: 0.7),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(
                                color: AppColors.primary,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: state.isReplying
                            ? null
                            : () => _sendReply(ticket),
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Center(
                            child: state.isReplying
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(
                                    Icons.send_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
