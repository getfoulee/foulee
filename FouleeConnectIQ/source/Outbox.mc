import Toybox.Application.Storage;
import Toybox.Communications;
import Toybox.Lang;

//! Messages for the phone that must arrive, not just be tried once: a session
//! summary (ADR 0009, D2), the end of a session (D7), a glass of water (D8). Each waits in Storage
//! until a transmit of it completes, oldest first, so a phone out of range or
//! an app closed in between loses nothing. The snapshot stays out of it: it is
//! a whole state, and the next one replaces it.
(:background)
module Outbox {

    const KEY_MESSAGES = "outbox";

    //! A few days of sessions (a summary and an end each) and glasses. Past it
    //! the oldest goes: a phone that has not been seen for that long is better
    //! served by Garmin Connect, which has every session anyway.
    const CAPACITY = 32;

    //! A summary carries its route, about a kilobyte (#782): 32 of them would
    //! not fit the background service's memory once loaded. Past this many,
    //! the oldest summary goes, whatever else waits.
    const SUMMARY_CAPACITY = 8;

    //! What the outbox holds: a message dictionary, its route included.
    typedef Message as Dictionary<String, Number or String or Array<Number>>;

    function enqueue(message as Message) as Void {
        var messages = load();
        messages.add(message);
        if (messages.size() > CAPACITY) {
            messages = messages.slice(messages.size() - CAPACITY, null);
        }
        store(withoutExtraSummaries(messages));
    }

    //! The message to send next, or null when everything got through.
    function peek() as Message? {
        var messages = load();
        return messages.size() > 0 ? messages[0] : null;
    }

    //! Drops `sent` once the phone has it, only if it is still the head: the
    //! open app and the background service may both have sent and dropped in
    //! between, and a blind drop would lose a message never sent (#782).
    function dropHead(sent as Message) as Void {
        var messages = load();
        if (messages.size() > 0 && isSame(messages[0], sent)) {
            store(messages.slice(1, null));
        }
    }

    //! Same type, same instant or id: what tells two messages apart.
    function isSame(a as Message, b as Message) as Boolean {
        var keys = ["t", "start", "sent", "id"] as Array<String>;
        for (var i = 0; i < keys.size(); i += 1) {
            var left = a.get(keys[i]);
            var right = b.get(keys[i]);
            if (left == null ? right != null : !left.equals(right)) {
                return false;
            }
        }
        return true;
    }

    //! Keeps the newest `SUMMARY_CAPACITY` summaries, every other message.
    function withoutExtraSummaries(messages as Array<Message>) as Array<Message> {
        var kept = [] as Array<Message>;
        var summaries = 0;
        for (var i = messages.size() - 1; i >= 0; i -= 1) {
            var isSummary = messages[i].hasKey("route");
            if (isSummary) {
                summaries += 1;
            }
            if (!isSummary || summaries <= SUMMARY_CAPACITY) {
                kept.add(messages[i]);
            }
        }
        return kept.reverse();
    }

    //! Writes the queue; a full Storage drops the oldest message and tries
    //! again rather than throwing (#782), so ending a session never crashes
    //! the app after its FIT file is saved.
    function store(messages as Array<Message>) as Void {
        while (true) {
            try {
                Storage.setValue(KEY_MESSAGES, messages as Storage.ValueType);
                return;
            } catch (ex) {
                if (messages.size() == 0) {
                    return;
                }
                messages = messages.slice(1, null);
            }
        }
    }

    function load() as Array<Message> {
        var stored = Storage.getValue(KEY_MESSAGES);
        if (stored instanceof Lang.Array) {
            return stored as Array<Message>;
        }
        return [] as Array<Message>;
    }
}

//! Sends the outbox, oldest first, then runs `next` once the last transmit
//! completes or the first one fails: the background service goes on to its
//! snapshot, the open app has nothing more to do. Returns false when nothing
//! was sent, `next` then being the caller's to run.
(:background)
function deliverOutbox(next as (Method() as Void)?) as Boolean {
    var message = Outbox.peek();
    if (message == null || !(Toybox has :Communications) || !$.isPhoneReachable()) {
        return false;
    }
    try {
        Communications.transmit(message as Communications.TransmitType, null, new $.OutboxListener(message as Outbox.Message, next));
    } catch (ex) {
        return false;
    }
    return true;
}

(:background)
class OutboxListener extends Communications.ConnectionListener {
    private var _next as (Method() as Void)?;
    private var _sent as Outbox.Message;

    function initialize(sent as Outbox.Message, next as (Method() as Void)?) {
        ConnectionListener.initialize();
        _sent = sent;
        _next = next;
    }

    function onComplete() as Void {
        Outbox.dropHead(_sent);
        if (!$.deliverOutbox(_next)) {
            finish();
        }
    }

    function onError() as Void {
        finish();
    }

    private function finish() as Void {
        var next = _next;
        if (next != null) {
            next.invoke();
        }
    }
}
