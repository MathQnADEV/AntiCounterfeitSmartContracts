// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract SupplyChainObat {

    // 1. Enum untuk mendefinisikan peran dan status
    enum Role { NONE, PABRIK, DISTRIBUTOR, APOTEK }
    enum Status { DIPRODUKSI, DALAM_DISTRIBUSI, DI_APOTEK, TERJUAL }

    // 2. Struct untuk menyimpan data riwayat perjalanan obat
    struct Riwayat {
        address lokasi;         // Alamat wallet pemilik saat ini
        uint256 timestamp;      // Waktu transaksi
        string keterangan;      // Keterangan singkat (misal: "Dikirim oleh distributor X")
    }

    // 3. Struct utama untuk setiap obat
    struct Obat {
        string idObat;                  // ID unik obat (dari barcode/QR code)
        string namaObat;
        string pabrik;                  // Nama pabrik
        uint256 tanggalProduksi;
        uint256 tanggalKadaluarsa;
        string nomorBatch;
        Status status;
        address pemilikSaatIni;          // Alamat wallet yang saat ini memegang obat
        Riwayat[] riwayatPerjalanan;     // Array yang menyimpan semua perpindahan
    }

    // 4. State Variables (Variabel Penyimpanan Kontrak)
    address public owner;
    mapping(string => Obat) public dataObat; // Menghubungkan ID Obat -> data Obat
    mapping(address => Role) public peserta; // Menghubungkan alamat wallet -> Role
    mapping(address => string) public namaPeserta; // Menyimpan nama peserta untuk ditampilkan

    // 5. Events untuk notifikasi ke aplikasi luar (frontend)
    event ObatDitambahkan(string idObat, string namaObat, address indexed olehPabrik);
    event StatusDiubah(string idObat, Status statusBaru, address indexed oleh, string keterangan);
    event PesertaTerdaftar(address indexed alamat, Role peran, string nama);

    // 6. Modifier untuk kontrol akses
    modifier onlyOwner() {
        require(msg.sender == owner, "Hanya owner kontrak yang bisa melakukan ini");
        _;
    }

    modifier onlyPeserta(Role _role) {
        require(peserta[msg.sender] == _role, "Anda tidak memiliki izin untuk role ini");
        _;
    }

    // 7. Constructor, dijalankan sekali saat kontrak di-deploy
    constructor() {
        owner = msg.sender;
    }

    // --- FUNGSI-FUNGSI UTAMA ---

    /**
     * @dev Owner (admin) mendaftarkan peserta baru (pabrik, distributor, apotek)
     */
    function daftarPeserta(address _alamat, Role _role, string memory _nama) public onlyOwner {
        peserta[_alamat] = _role;
        namaPeserta[_alamat] = _nama;
        emit PesertaTerdaftar(_alamat, _role, _nama);
    }

    /**
     * @dev Pabrik menambahkan data obat baru ke blockchain
     */
/**
 * @dev Pabrik menambahkan data obat baru ke blockchain
 */
function tambahObat(
    string memory _idObat,
    string memory _namaObat,
    string memory _pabrik,
    uint256 _tanggalKadaluarsa,
    string memory _nomorBatch
) public onlyPeserta(Role.PABRIK) {
    // Pastikan ID obat belum pernah didaftarkan
    require(dataObat[_idObat].pemilikSaatIni == address(0), "Obat dengan ID ini sudah terdaftar");

    // Buat referensi ke struct Obat di storage
    Obat storage obatBaru = dataObat[_idObat];

    // Isi semua field struct
    obatBaru.idObat = _idObat;
    obatBaru.namaObat = _namaObat;
    obatBaru.pabrik = _pabrik;
    obatBaru.tanggalProduksi = block.timestamp;
    obatBaru.tanggalKadaluarsa = _tanggalKadaluarsa;
    obatBaru.nomorBatch = _nomorBatch;
    obatBaru.status = Status.DIPRODUKSI;
    obatBaru.pemilikSaatIni = msg.sender;

    // Sekarang kita bisa push ke riwayatPerjalanan karena ini adalah array storage
    obatBaru.riwayatPerjalanan.push(Riwayat({
        lokasi: msg.sender,
        timestamp: block.timestamp,
        keterangan: "Obat diproduksi"
    }));

    emit ObatDitambahkan(_idObat, _namaObat, msg.sender);
}

    /**
     * @dev Pabrik atau Distributor memindahkan obat ke pihak berikutnya
     * Fungsi ini fleksibel, bisa untuk Pabrik -> Distributor atau Distributor -> Apotek
     */
    function pindahObat(string memory _idObat, address _alamatPemilikBaru) public {
        require(peserta[msg.sender] == Role.PABRIK || peserta[msg.sender] == Role.DISTRIBUTOR, "Hanya Pabrik atau Distributor yang bisa memindahkan");
        require(dataObat[_idObat].pemilikSaatIni == msg.sender, "Anda bukan pemilik obat ini saat ini");
        require(peserta[_alamatPemilikBaru] != Role.NONE, "Alamat tujuan tidak terdaftar");

        // Tentukan status baru berdasarkan role penerima
        Status statusBaru;
        string memory keterangan;
        if (peserta[_alamatPemilikBaru] == Role.DISTRIBUTOR) {
            statusBaru = Status.DALAM_DISTRIBUSI;
            keterangan = string(abi.encodePacked("Diterima oleh distributor: ", namaPeserta[_alamatPemilikBaru]));
        } else if (peserta[_alamatPemilikBaru] == Role.APOTEK) {
            statusBaru = Status.DI_APOTEK;
            keterangan = string(abi.encodePacked("Diterima oleh apotek: ", namaPeserta[_alamatPemilikBaru]));
        } else {
            revert("Pemindahan ke role ini tidak didukung");
        }

        // Update data obat
        dataObat[_idObat].status = statusBaru;
        dataObat[_idObat].pemilikSaatIni = _alamatPemilikBaru;

        // Tambahkan riwayat baru
        dataObat[_idObat].riwayatPerjalanan.push(Riwayat({
            lokasi: _alamatPemilikBaru,
            timestamp: block.timestamp,
            keterangan: keterangan
        }));

        emit StatusDiubah(_idObat, statusBaru, msg.sender, keterangan);
    }

    /**
     * @dev Apotek menjual obat ke konsumen (menandai sebagai terjual)
     */
    function jualObat(string memory _idObat) public onlyPeserta(Role.APOTEK) {
        require(dataObat[_idObat].pemilikSaatIni == msg.sender, "Anda bukan pemilik obat ini");
        require(dataObat[_idObat].status == Status.DI_APOTEK, "Obat harus berstatus di apotek untuk dijual");

        dataObat[_idObat].status = Status.TERJUAL;
        dataObat[_idObat].pemilikSaatIni = address(0); // Tidak ada pemilik spesifik di blockchain

        dataObat[_idObat].riwayatPerjalanan.push(Riwayat({
            lokasi: address(0),
            timestamp: block.timestamp,
            keterangan: "Obat terjual ke konsumen"
        }));

        emit StatusDiubah(_idObat, Status.TERJUAL, msg.sender, "Obat terjual");
    }

    /**
     * @dev Fungsi publik untuk siapa saja (termasuk konsumen) melihat riwayat lengkap obat
     */
    function lihatRiwayatObat(string memory _idObat) public view returns (Obat memory) {
        require(dataObat[_idObat].pemilikSaatIni != address(0) || dataObat[_idObat].status == Status.TERJUAL, "Obat dengan ID ini tidak ditemukan");
        return dataObat[_idObat];
    }
}