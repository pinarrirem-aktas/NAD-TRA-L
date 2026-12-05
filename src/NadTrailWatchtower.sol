// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface INadTrailRegistry {
    function getReputation(address watcher) external view returns (uint256 score);
    function isTrustedWatcher(address watcher) external view returns (bool trusted);
    function getAgentSignal(address watcher)
        external
        view
        returns (
            bool trusted,
            uint256 score,
            uint32 activeDays,
            uint32 anomalyFlags,
            uint32 totalReviews
        );
}

contract NadTrailWatchtower is INadTrailRegistry {
    uint256 public constant COOLDOWN_SECONDS = 60;
    uint256 public constant BURST_WINDOW = 600;
    uint32 public constant BURST_LIMIT = 4;
    uint256 public constant TRUST_THRESHOLD = 40;

    struct Review {
        address watcher;
        address timelock;
        bytes32 operationId;
        bytes4 selector;
        uint8 riskLevel;
        bool isPreExecution;
        uint64 timestamp;
        string note;
    }

    struct WatcherProfile {
        uint256 score;
        uint32 totalReviews;
        uint32 earlyCatches;
        uint32 activeDays;
        uint32 anomalyFlags;
        uint64 lastReviewAt;
        uint64 lastActiveDay;
        uint64 windowStart;
        uint32 windowCount;
        string lensHandle;
    }

    mapping(address => WatcherProfile) public profiles;
    mapping(address => mapping(bytes32 => bool)) public hasReviewed;
    mapping(bytes32 => Review[]) private _operationReviews;
    address[] public watcherList;
    mapping(address => bool) private _isKnownWatcher;

    event ReviewSubmitted(
        address indexed watcher,
        address indexed timelock,
        bytes32 indexed operationId,
        bytes4 selector,
        uint8 riskLevel,
        bool isPreExecution,
        uint256 awardedPoints,
        bool anomalyTriggered
    );

    event LensHandleUpdated(address indexed watcher, string lensHandle);
    event AnomalyFlagged(address indexed watcher, uint32 totalFlags, uint64 timestamp);

    error AlreadyReviewed();
    error CooldownActive(uint256 retryAfterSeconds);
    error InvalidRiskLevel();
    error InvalidAddress();
    error NoteTooLong();

    function submitReview(
        address timelock,
        bytes32 operationId,
        bytes4 selector,
        uint8 riskLevel,
        bool isPreExecution,
        string calldata note
    ) external {
        if (timelock == address(0)) revert InvalidAddress();
        if (riskLevel < 1 || riskLevel > 3) revert InvalidRiskLevel();
        if (bytes(note).length > 280) revert NoteTooLong();
        if (hasReviewed[msg.sender][operationId]) revert AlreadyReviewed();

        WatcherProfile storage p = profiles[msg.sender];

        if (p.lastReviewAt != 0 && block.timestamp < uint256(p.lastReviewAt) + COOLDOWN_SECONDS) {
            revert CooldownActive((uint256(p.lastReviewAt) + COOLDOWN_SECONDS) - block.timestamp);
        }

        if (!_isKnownWatcher[msg.sender]) {
            _isKnownWatcher[msg.sender] = true;
            watcherList.push(msg.sender);
        }

        bool anomalyTriggered = false;
        if (p.windowStart == 0 || block.timestamp > uint256(p.windowStart) + BURST_WINDOW) {
            p.windowStart = uint64(block.timestamp);
            p.windowCount = 1;
        } else {
            p.windowCount += 1;
            if (p.windowCount > BURST_LIMIT) {
                anomalyTriggered = true;
                p.anomalyFlags += 1;
                emit AnomalyFlagged(msg.sender, p.anomalyFlags, uint64(block.timestamp));
            }
        }

        uint64 currentDay = uint64(block.timestamp / 1 days);
        bool isNewDay = (p.lastActiveDay != currentDay);
        if (isNewDay) {
            p.activeDays += 1;
            p.lastActiveDay = currentDay;
        }

        uint256 points = 0;
        if (anomalyTriggered) {
            if (p.score >= 5) {
                p.score -= 5;
            } else {
                p.score = 0;
            }
        } else {
            points = isPreExecution ? 15 : 5;
            if (riskLevel == 3 && isPreExecution) {
                points += 10;
            }
            if (isNewDay) {
                points += 10;
            }
            p.score += points;
        }

        p.totalReviews += 1;
        if (isPreExecution) {
            p.earlyCatches += 1;
        }
        p.lastReviewAt = uint64(block.timestamp);
        hasReviewed[msg.sender][operationId] = true;

        _operationReviews[operationId].push(
            Review({
                watcher: msg.sender,
                timelock: timelock,
                operationId: operationId,
                selector: selector,
                riskLevel: riskLevel,
                isPreExecution: isPreExecution,
                timestamp: uint64(block.timestamp),
                note: note
            })
        );

        emit ReviewSubmitted(
            msg.sender,
            timelock,
            operationId,
            selector,
            riskLevel,
            isPreExecution,
            points,
            anomalyTriggered
        );
    }

    function setLensHandle(string calldata handle) external {
        if (bytes(handle).length > 64) revert NoteTooLong();
        if (!_isKnownWatcher[msg.sender]) {
            _isKnownWatcher[msg.sender] = true;
            watcherList.push(msg.sender);
        }
        profiles[msg.sender].lensHandle = handle;
        emit LensHandleUpdated(msg.sender, handle);
    }

    function getReputation(address watcher) external view override returns (uint256) {
        return profiles[watcher].score;
    }

    function isTrustedWatcher(address watcher) public view override returns (bool) {
        WatcherProfile memory p = profiles[watcher];
        return p.score >= TRUST_THRESHOLD && p.anomalyFlags == 0;
    }

    function getAgentSignal(address watcher)
        external
        view
        override
        returns (
            bool trusted,
            uint256 score,
            uint32 activeDays,
            uint32 anomalyFlags,
            uint32 totalReviews
        )
    {
        WatcherProfile memory p = profiles[watcher];
        return (
            isTrustedWatcher(watcher),
            p.score,
            p.activeDays,
            p.anomalyFlags,
            p.totalReviews
        );
    }

    function getOperationReviews(bytes32 operationId) external view returns (Review[] memory) {
        return _operationReviews[operationId];
    }

    function getWatcherCount() external view returns (uint256) {
        return watcherList.length;
    }
}
