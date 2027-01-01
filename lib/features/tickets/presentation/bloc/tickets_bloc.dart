import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/create_support_ticket_usecase.dart';
import '../../domain/usecases/get_tickets_usecase.dart';
import 'tickets_event.dart';
import 'tickets_state.dart';

class TicketsBloc extends Bloc<TicketsEvent, TicketsState> {
  static const int _defaultLimit = 10;
  final GetTicketsUseCase getTicketsUseCase;
  final CreateSupportTicketUseCase createSupportTicketUseCase;

  TicketsBloc({
    required this.getTicketsUseCase,
    required this.createSupportTicketUseCase,
  }) : super(const TicketsState(isLoading: true)) {
    on<LoadTicketsEvent>(_onLoadTickets);
    on<LoadMoreTicketsEvent>(_onLoadMoreTickets);
    on<CreateSupportTicketEvent>(_onCreateSupportTicket);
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
      emit(
        state.copyWith(
          isLoading: false,
          tickets: tickets,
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
}
