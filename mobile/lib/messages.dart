// The messages shown to the user. They match the web client word for word,
// so both apps say the same thing in the same situation.

/// Another client changed the asset first (HTTP 409).
const conflictMessage =
    'Someone else changed this asset. The latest values are shown below. '
    'Review them and save again.';

/// The asset was deleted by someone else (HTTP 404).
const goneMessage =
    'That asset no longer exists. It was deleted by someone else.';

/// We had the edit form open when someone else deleted the asset.
const editingDeletedMessage =
    'The asset you were editing was deleted by someone else.';

/// A save or delete failed because the server could not be reached.
const saveFailedMessage =
    'Could not reach the server. Your change was not saved.';

/// Loading the list failed.
const loadFailedMessage = 'Could not load assets.';

/// Success messages, same wording as the web client.
const addedMessage = 'Asset added.';
const savedMessage = 'Changes saved.';
const deletedMessage = 'Asset deleted.';

/// Offline queue messages.
const queuedMessage =
    'You are offline. Your change is saved here and will sync when the '
    'connection returns.';

String _changes(int n) => n == 1 ? '1 offline change' : '$n offline changes';

String pendingMessage(int n) => '${_changes(n)} waiting to sync.';

String syncedMessage(int n) => '${_changes(n)} synced.';

String droppedMessage(int n) =>
    '${_changes(n)} could not be applied because someone else changed or '
    'deleted the asset.';

String syncedAndDroppedMessage(int synced, int dropped) =>
    '${_changes(synced)} synced. $dropped could not be applied because '
    'someone else changed or deleted the asset.';
