import 'dart:async';
import 'package:flutter/material.dart';
import '../drivers/driver_factory.dart';
import '../enums/note_type.dart';
import '../events/event_bus.dart';
import '../events/special/event_sync.dart';
import '../events/special/event_book.dart';
import '../manager/app_config_manager.dart';
import '../manager/dao_manager.dart';
import '../models/vo/user_note_vo.dart';
import '../models/dto/note_filter_dto.dart';

/// 普通记事列表 Provider（仅展示 NOTE 类型的笔记，排除报表与待办）。
///
/// 报表列表由独立的 [ReportListProvider]（report_list_provider.dart）承载，
/// 两者通过 NoteChangedEvent 的 noteType 分流，互不串台。
class NoteListProvider extends ChangeNotifier {
  late final StreamSubscription _syncSubscription;
  late final StreamSubscription _noteChangedSubscription;

  /// 普通记事固定查询的类型
  final String _noteType = NoteType.note.code;

  /// 笔记列表
  final List<UserNoteVO> _notes = [];
  List<UserNoteVO> get notes => _notes;

  /// 是否加载中
  bool _loading = false;
  bool get loading => _loading;

  /// 是否还有更多数据
  bool _hasMore = true;
  bool get hasMore => _hasMore;

  /// 当前页码
  int _page = 1;

  /// 每页数量
  static const int _pageSize = 20;

  /// 搜索关键字
  String? _keyword;
  String? get keyword => _keyword;

  /// 分组筛选代码列表
  List<String>? _groupCodes;
  List<String>? get groupCodes => _groupCodes;

  NoteListProvider() {
    _syncSubscription = EventBus.instance.on<SyncCompletedEvent>((event) {
      loadNotes();
    });

    _noteChangedSubscription = EventBus.instance.on<NoteChangedEvent>((event) {
      // 仅普通记事变化时刷新本列表，报表变化由 ReportListProvider 处理
      if (event.note.noteType != _noteType) return;
      loadNotes(true);
    });
  }

  @override
  void dispose() {
    _syncSubscription.cancel();
    _noteChangedSubscription.cancel();
    super.dispose();
  }

  Future<void> setKeyword(String keyword) async {
    _keyword = keyword;
    loadNotes(true);
  }

  /// 设置分组筛选
  Future<void> setGroupCodes(List<String>? groupCodes) async {
    _groupCodes = groupCodes;
    loadNotes(true);
  }

  /// 加载笔记列表
  /// [refresh] 是否刷新列表，如果为 true 则清空现有数据并重置页码
  Future<void> loadNotes([bool refresh = true]) async {
    if (_loading) return;
    if (!refresh && !_hasMore) return;

    _loading = true;
    if (refresh) {
      _page = 1;
      _hasMore = true;
    }
    try {
      final filter = NoteFilterDTO(
        keyword: _keyword,
        groupCodes: _groupCodes,
        noteType: _noteType,
      );

      final rawNotes = await DaoManager.noteDao.listAll(
        limit: _pageSize,
        offset: (_page - 1) * _pageSize,
        filter: filter,
      );

      if (refresh) _notes.clear();

      for (final n in rawNotes) {
        final vo = UserNoteVO.fromAccountNote(n, null);
        if (!_notes.any((existing) => existing.id == vo.id)) {
          _notes.add(vo);
        }
      }
      _hasMore = rawNotes.length >= _pageSize;
      _page++;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// 加载更多笔记
  Future<void> loadMore() async {
    _page++;
    await loadNotes(false);
  }

  /// 删除笔记
  Future<bool> deleteNote(UserNoteVO note) async {
    final result = await DriverFactory.driver
        .deleteNote(AppConfigManager.instance.userId, note.accountBookId, note.id);
    if (result.ok) {
      _notes.remove(note);
      notifyListeners();
    }
    return result.ok;
  }
}
