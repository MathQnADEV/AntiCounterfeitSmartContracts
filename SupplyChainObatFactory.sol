// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {SupplyChainObat} from "./SupplyChainObat.sol";

/**
 * @title SupplyChainFactory
 * @dev Kontrak untuk membuat instance baru dari SupplyChainObat.
 * Siapa pun bisa membuat rantai pasokan baru, dan factory akan melacaknya.
 */
contract SupplyChainFactory {
    address public owner;
    bool public paused;

    struct SupplyChainInstance {
        address supplyChainAddress;
        address owner; // Owner dari instance rantai pasokan ini
        string name;
        uint256 creationTime;
    }

    SupplyChainInstance[] public allSupplyChains;
    mapping(address => SupplyChainInstance[]) public userSupplyChains;

    event SupplyChainCreated(address indexed newContractAddress, string name, address indexed creator);

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner.");
        _;
    }

    modifier notPaused() {
        require(!paused, "Factory is paused");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /**
     * @dev Membuat instance baru dari kontrak SupplyChainObat.
     * Pemanggil fungsi akan menjadi owner dari kontrak baru.
     * @param _name Nama untuk rantai pasokan baru ini.
     */
    function createSupplyChain(string memory _name) external notPaused {
        // Buat instance baru dari SupplyChainObat, dan kirimkan msg.sender sebagai owner-nya
        SupplyChainObat newSupplyChain = new SupplyChainObat(msg.sender);
        address newAddress = address(newSupplyChain);

        // Simpan metadata dari instance yang baru dibuat
        SupplyChainInstance memory instance = SupplyChainInstance({
            supplyChainAddress: newAddress,
            owner: msg.sender,
            name: _name,
            creationTime: block.timestamp
        });

        allSupplyChains.push(instance);
        userSupplyChains[msg.sender].push(instance);

        emit SupplyChainCreated(newAddress, _name, msg.sender);
    }

    /**
     * @dev Mendapatkan semua rantai pasokan yang dibuat oleh pengguna tertentu.
     */
    function getUserSupplyChains(address _user) external view returns (SupplyChainInstance[] memory) {
        return userSupplyChains[_user];
    }

    /**
     * @dev Mendapatkan semua rantai pasokan yang pernah dibuat.
     */
    function getAllSupplyChains() external view returns (SupplyChainInstance[] memory) {
        return allSupplyChains;
    }

    /**
     * @dev Hanya owner factory yang bisa pause/unpause pembuatan rantai pasokan baru.
     */
    function togglePause() external onlyOwner {
        paused = !paused;
    }
}