import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/ticket_entity.dart';
import '../../domain/usecases/create_support_ticket_usecase.dart';
import '../../domain/usecases/get_ticket_messages_usecase.dart';
import '../../domain/usecases/get_tickets_usecase.dart';
import '../../domain/usecases/reply_ticket_usecase.dart';
import 'tickets_event.dart';
import 'tickets_state.dart';

class TicketsBloc extends Bloc<TicketsEvent, TicketsState> {
  static const int _defaultLimit = 10;
  final GetTicketsUseCase getTicketsUseCase;
  final CreateSupportTicketUseCase createSupportTicketUseCase;
  final GetTicketMessagesUseCase? getTicketMessagesUseCase;
  final ReplyTicketUseCase? replyTicketUseCase;

  TicketsBloc({
    required this.getTicketsUseCase,
    required this.createSupportTicketUseCase,
    this.getTicketMessagesUseCase,
    this.replyTicketUseCase,
  }) : super(const TicketsState(isLoading: true)) {
    on<LoadTicketsEvent>(_onLoadTickets);
    on<LoadMoreTicketsEvent>(_onLoadMoreTickets);
    on<CreateSupportTicketEvent>(_onCreateSupportTicket);
    on<LoadTicketMessagesEvent>(_onLoadTicketMessages);
    on<ReplyTicketEvent>(_onReplyTicket);
  }

  Future<void> _onLoadTickets(
    LoadTicketsEvent event,
    Emitter<TicketsState> emit,
  ) async {
    final effectiveStatus = event.status ?? state.selectedStatus;
    final effectiveSearch = event.search ?? state.searchQuery;
    emit(
      state.copyWith(
        isLoading: true,
        currentPage: event.page,
        selectedStatus: effectiveStatus,
        searchQuery: effectiveSearch,
        clearError: true,
        clearSubmitSuccess: true,
      ),
    );
    try {
      final tickets = await getTicketsUseCase(
        page: event.page,
        limit: event.limit,
        status: effectiveStatus,
        search: effectiveSearch,
      );
      final mergedTickets = tickets.map((t) {
        if (t.replies.isNotEmpty) return t;
        for (final existing in state.tickets) {
          if ((existing.id == t.id ||
                  existing.ticketNumber == t.ticketNumber) &&
              existing.replies.isNotEmpty) {
            return TicketEntity(
              id: t.id,
              ticketNumber: t.ticketNumber,
              category: t.category,
              bookingId: t.bookingId,
              priority: t.priority,
              subject: t.subject,
              message: t.message,
              status: t.status,
              createdAt: t.createdAt,
              replies: existing.replies,
            );
          }
        }
        return t;
      }).toList();
      emit(
        state.copyWith(
          isLoading: false,
          tickets: mergedTickets,
          currentPage: event.page,
          hasMore: tickets.length >= event.limit,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  Future<void> _onLoadMoreTickets(
    LoadMoreTicketsEvent event,
    Emitter<TicketsState> emit,
  ) async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;

    final nextPage = state.currentPage + 1;
    emit(state.copyWith(isLoadingMore: true, clearError: true));
    try {
      final moreTickets = await getTicketsUseCase(
        page: nextPage,
        limit: _defaultLimit,
        status: state.selectedStatus,
        search: state.searchQuery,
      );
      emit(
        state.copyWith(
          isLoadingMore: false,
          currentPage: nextPage,
          tickets: [...state.tickets, ...moreTickets],
          hasMore: moreTickets.length >= _defaultLimit,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  Future<void> _onCreateSupportTicket(
    CreateSupportTicketEvent event,
    Emitter<TicketsState> emit,
  ) async {
    emit(
      state.copyWith(
        isSubmitting: true,
        clearError: true,
        clearSubmitSuccess: true,
      ),
    );
    try {
      final created = await createSupportTicketUseCase(
        category: event.category,
        subject: event.subject,
        message: event.message,
        bookingId: event.bookingId,
        priority: event.priority,
      );
      emit(
        state.copyWith(
          isSubmitting: false,
          tickets: [created, ...state.tickets],
          submitSuccessMessage: 'Ticket submitted successfully!',
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  Future<void> _onLoadTicketMessages(
    LoadTicketMessagesEvent event,
    Emitter<TicketsState> emit,
  ) async {
    if (getTicketMessagesUseCase == null) return;
    emit(state.copyWith(isLoadingMessages: true, clearError: true));
    try {
      final messages = await getTicketMessagesUseCase!(ticketId: event.ticketId);
      final updatedTickets = state.tickets.map((t) {
        if (t.id == event.ticketId || t.ticketNumber == event.ticketId) {
          return TicketEntity(
            id: t.id,
            ticketNumber: t.ticketNumber,
            category: t.category,
            bookingId: t.bookingId,
            priority: t.priority,
            subject: t.subject,
            message: t.message,
            status: t.status,
            createdAt: t.createdAt,
            replies: messages,
          );
        }
        return t;
      }).toList();
      emit(state.copyWith(isLoadingMessages: false, tickets: updatedTickets));
    } catch (e) {
      emit(
        state.copyWith(
          isLoadingMessages: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }

  Future<void> _onReplyTicket(
    ReplyTicketEvent event,
    Emitter<TicketsState> emit,
  ) async {
    if (replyTicketUseCase == null) return;
    emit(state.copyWith(isReplying: true, clearError: true));
    try {
      final reply = await replyTicketUseCase!(
        ticketId: event.ticketId,
        message: event.message,
      );
      final updatedTickets = state.tickets.map((t) {
        if (t.id == event.ticketId || t.ticketNumber == event.ticketId) {
          final alreadyExists = t.replies.any(
            (r) => r.id.isNotEmpty && r.id == reply.id,
          );
          if (alreadyExists) return t;
          return TicketEntity(
            id: t.id,
            ticketNumber: t.ticketNumber,
            category: t.category,
            bookingId: t.bookingId,
            priority: t.priority,
            subject: t.subject,
            message: t.message,
            status: t.status,
            createdAt: t.createdAt,
            replies: [...t.replies, reply],
          );
        }
        return t;
      }).toList();
      emit(state.copyWith(isReplying: false, tickets: updatedTickets));
    } catch (e) {
      emit(
        state.copyWith(
          isReplying: false,
          errorMessage: e.toString().replaceFirst('Exception: ', ''),
        ),
      );
    }
  }
}
