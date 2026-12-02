import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.WatchUi;

//! « Bassin » (#846), asked before a swim: the watch counts a length at each
//! turn and needs to know how long one is. The last pool comes first, then
//! the other presets, then « Autre longueur » and its picker.
(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
module PoolMenu {

    function push() as Void {
        var menu = new WatchUi.Menu2({:title => WatchUi.loadResource($.Rez.Strings.PoolTitle) as String});
        var pools = PoolLength.choices(PoolLength.last());
        for (var i = 0; i < pools.size(); i += 1) {
            menu.addItem(new WatchUi.MenuItem(PoolLength.label(pools[i]), null, pools[i], null));
        }
        menu.addItem(new WatchUi.MenuItem(WatchUi.loadResource($.Rez.Strings.PoolOther) as String, null, :other, null));
        WatchUi.pushView(menu, new PoolMenuDelegate(), WatchUi.SLIDE_LEFT);
    }

    //! Remembers the pool for the next swim, then swims in it.
    function swim(meters as Float) as Void {
        PoolLength.remember(meters);
        SessionFlow.start(SportCatalog.POOL_SWIMMING, meters);
    }
}

(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
class PoolMenuDelegate extends WatchUi.Menu2InputDelegate {

    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        var id = item.getId();
        if (id instanceof Lang.Float) {
            PoolMenu.swim(id);
            return;
        }
        var picker = new PoolPicker();
        WatchUi.pushView(picker, new PoolPickerDelegate(), WatchUi.SLIDE_LEFT);
    }
}

//! Any other pool, to the metre, starting on the last one.
(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
class PoolPicker extends WatchUi.Picker {

    function initialize() {
        var title = new WatchUi.Text({
            :text => WatchUi.loadResource($.Rez.Strings.PoolTitle) as String,
            :locX => WatchUi.LAYOUT_HALIGN_CENTER,
            :locY => WatchUi.LAYOUT_VALIGN_BOTTOM,
            :color => Graphics.COLOR_WHITE
        });
        var last = PoolLength.last();
        var start = last != null ? Math.round(last).toNumber() : Math.round(PoolLength.PRESETS[0]).toNumber();
        Picker.initialize({
            :title => title,
            :pattern => [new PoolMetersFactory()] as Array<PickerFactory or Drawable>,
            :defaults => [start - PoolLength.MIN_METERS] as Array<Number>
        });
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        Picker.onUpdate(dc);
    }
}

(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
class PoolPickerDelegate extends WatchUi.PickerDelegate {

    function initialize() {
        PickerDelegate.initialize();
    }

    function onAccept(values as Array) as Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        PoolMenu.swim((values[0] as Number).toFloat());
        return true;
    }

    function onCancel() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}

//! The metres from `PoolLength.MIN_METERS` to `MAX_METERS`, one by one.
(:typecheck([disableBackgroundCheck, disableGlanceCheck]))
class PoolMetersFactory extends WatchUi.PickerFactory {

    function initialize() {
        PickerFactory.initialize();
    }

    function getSize() as Number {
        return PoolLength.MAX_METERS - PoolLength.MIN_METERS + 1;
    }

    function getValue(index as Number) as Object? {
        return PoolLength.MIN_METERS + index;
    }

    function getDrawable(index as Number, selected as Boolean) as Drawable? {
        return new WatchUi.Text({
            :text => (PoolLength.MIN_METERS + index).format("%d") + " m",
            :color => Graphics.COLOR_WHITE,
            :font => Graphics.FONT_NUMBER_MEDIUM,
            :locX => WatchUi.LAYOUT_HALIGN_CENTER,
            :locY => WatchUi.LAYOUT_VALIGN_CENTER
        });
    }
}
