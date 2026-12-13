polkit.addRule(function(action, subject) {
    if (
        action.id === "org.freedesktop.systemd1.manage-units" &&
        action.lookup("unit") === "hkk-charge-full.service" &&
        ["start", "stop"].indexOf(action.lookup("verb")) !== -1 &&
        subject.active &&
        subject.local &&
        subject.isInGroup("wheel")
    ) {
        return polkit.Result.YES;
    }
});
