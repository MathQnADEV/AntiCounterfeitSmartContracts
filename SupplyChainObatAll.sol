// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// =========================================================================
// KONTRAK UTAMA: TEMPLATE RANTAI PASOKAN OBAT
// =========================================================================
/**
 * @title SupplyChainObat
 * @dev Kontrak untuk melacak perjalanan obat dari pabrik ke konsumen.
 * Kontrak ini dibuat oleh SupplyChainFactory.
 */
contract SupplyChainObat {

    // 1. Enum untuk mendefinisikan peran dan status
    enum Role { NONE, PABRIK, DISTRIBUTOR, APOTEK }
    enum Status { DIPRODUKSI, DALAM_DISTRIBUSI, DI_APOTEK, TERJUAL }

    // 2. Struct untuk menyimpan data riwayat perjalanan obat
    struct Riwayat {
        address lokasi;         // Alamat wallet pemilik saat ini
        uint256 timestamp;      // Waktu transaksi
        string keterangan;      // Keterangan singkat
    }

    // 3. Struct utama untuk setiap obat
    struct Obat {
        string idObat;                  // ID unik obat (UUID v4)
        string namaObat;
        string pabrik;                  // Nama pabrik (diisi otomatis)
        uint256 tanggalProduksi;
        uint256 tanggalKadaluarsa;
        string nomorBatch;
        Status status;
        address pemilikSaatIni;
        Riwayat[] riwayatPerjalanan;
    }

    // 4. State Variables
    address public owner;
    mapping(string => Obat) public dataObat;
    mapping(address => Role) public peserta;
    mapping(address => string) public namaPeserta;

    // 5. Events
    event ObatDitambahkan(string idObat, string namaObat, address indexed olehPabrik);
    event StatusDiubah(string idObat, Status statusBaru, address indexed oleh, string keterangan);
    event PesertaTerdaftar(address indexed alamat, Role peran, string nama);

    // 6. Modifier
    modifier onlyOwner() {
        require(msg.sender == owner, "Hanya owner kontrak yang bisa melakukan ini");
        _;
    }

    modifier onlyPeserta(Role _role) {
        require(peserta[msg.sender] == _role, "Anda tidak memiliki izin untuk role ini");
        _;
    }

    // 7. Constructor
    // Constructor menerima alamat owner dari factory
    constructor(address _initialOwner) {
        owner = _initialOwner;
    }

    // --- FUNGSI-FUNGSI UTAMA ---
    function daftarPeserta(address _alamat, Role _role, string memory _nama) public onlyOwner {
        peserta[_alamat] = _role;
        namaPeserta[_alamat] = _nama;
        emit PesertaTerdaftar(_alamat, _role, _nama);
    }

    function tambahObat(string memory _idObat, string memory _namaObat, uint256 _tanggalKadaluarsa, string memory _nomorBatch) public onlyPeserta(Role.PABRIK) {
        require(bytes(namaPeserta[msg.sender]).length > 0, "Nama pabrik belum terdaftar untuk alamat ini");
        require(dataObat[_idObat].pemilikSaatIni == address(0), "Obat dengan ID ini sudah terdaftar");
        Obat storage obatBaru = dataObat[_idObat];
        obatBaru.idObat = _idObat; obatBaru.namaObat = _namaObat; obatBaru.pabrik = namaPeserta[msg.sender];
        obatBaru.tanggalProduksi = block.timestamp; obatBaru.tanggalKadaluarsa = _tanggalKadaluarsa;
        obatBaru.nomorBatch = _nomorBatch; obatBaru.status = Status.DIPRODUKSI; obatBaru.pemilikSaatIni = msg.sender;
        obatBaru.riwayatPerjalanan.push(Riwayat({lokasi: msg.sender, timestamp: block.timestamp, keterangan: "Obat diproduksi"}));
        emit ObatDitambahkan(_idObat, _namaObat, msg.sender);
    }

    function pindahObat(string memory _idObat, address _alamatPemilikBaru) public {
        require(peserta[msg.sender] == Role.PABRIK || peserta[msg.sender] == Role.DISTRIBUTOR, "Hanya Pabrik atau Distributor yang bisa memindahkan");
        require(dataObat[_idObat].pemilikSaatIni == msg.sender, "Anda bukan pemilik obat ini saat ini");
        require(peserta[_alamatPemilikBaru] != Role.NONE, "Alamat tujuan tidak terdaftar");
        Status statusBaru; string memory keterangan;
        if (peserta[_alamatPemilikBaru] == Role.DISTRIBUTOR) { statusBaru = Status.DALAM_DISTRIBUSI; keterangan = string(abi.encodePacked("Diterima oleh distributor: ", namaPeserta[_alamatPemilikBaru])); }
        else if (peserta[_alamatPemilikBaru] == Role.APOTEK) { statusBaru = Status.DI_APOTEK; keterangan = string(abi.encodePacked("Diterima oleh apotek: ", namaPeserta[_alamatPemilikBaru])); }
        else { revert("Pemindahan ke role ini tidak didukung"); }
        dataObat[_idObat].status = statusBaru; dataObat[_idObat].pemilikSaatIni = _alamatPemilikBaru;
        dataObat[_idObat].riwayatPerjalanan.push(Riwayat({lokasi: _alamatPemilikBaru, timestamp: block.timestamp, keterangan: keterangan}));
        emit StatusDiubah(_idObat, statusBaru, msg.sender, keterangan);
    }

    function jualObat(string memory _idObat) public onlyPeserta(Role.APOTEK) {
        require(dataObat[_idObat].pemilikSaatIni == msg.sender, "Anda bukan pemilik obat ini");
        require(dataObat[_idObat].status == Status.DI_APOTEK, "Obat harus berstatus di apotek untuk dijual");
        dataObat[_idObat].status = Status.TERJUAL; dataObat[_idObat].pemilikSaatIni = address(0);
        dataObat[_idObat].riwayatPerjalanan.push(Riwayat({lokasi: address(0), timestamp: block.timestamp, keterangan: "Obat terjual ke konsumen"}));
        emit StatusDiubah(_idObat, Status.TERJUAL, msg.sender, "Obat terjual");
    }

    function lihatRiwayatObat(string memory _idObat) public view returns (Obat memory) {
        require(dataObat[_idObat].pemilikSaatIni != address(0) || dataObat[_idObat].status == Status.TERJUAL, "Obat dengan ID ini tidak ditemukan");
        return dataObat[_idObat];
    }
}


// =========================================================================
// KONTRAK FACTORY: UNTUK MEMBUAT DAN MELOMAK SEMUA RANTAI PASOKAN
// =========================================================================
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