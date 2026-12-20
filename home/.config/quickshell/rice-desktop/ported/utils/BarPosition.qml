pragma Singleton

import QtQuick
import Quickshell

Singleton {
    function resolvedPosition(raw: var): string {
        const position = String(raw ?? "left").trim().toLowerCase().replace(/[-_]+/g, " ").replace(/\s+/g, " ");
        if (position === "top" || position.startsWith("top "))
            return "top";
        if (position === "bottom" || position.startsWith("bottom "))
            return "bottom";
        if (position === "right" || position.endsWith(" right"))
            return "right";
        if (position === "left" || position.endsWith(" left"))
            return "left";
        return "left";
    }

    function isHorizontal(position: string): bool {
        return ["top", "bottom"].includes(resolvedPosition(position));
    }

    function isLeft(position: string): bool {
        return resolvedPosition(position) === "left";
    }

    function isRight(position: string): bool {
        return resolvedPosition(position) === "right";
    }

    function isTop(position: string): bool {
        return resolvedPosition(position) === "top";
    }

    function isBottom(position: string): bool {
        return resolvedPosition(position) === "bottom";
    }
}
