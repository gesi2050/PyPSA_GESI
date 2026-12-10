# PyPSA_GESI 모형 설명서

> 한국 지역 단위 다중 에너지(전력·열·수소·전기차) 시스템 최적화 모형
> 개발: 녹색에너지전략연구소(GESI) · 기반 프레임워크: [PyPSA](https://pypsa.org) 0.31

---

## 목차

1. [모형 개요](#1-모형-개요)
2. [공간·시간 해상도](#2-공간시간-해상도)
3. [네트워크 구성요소](#3-네트워크-구성요소)
4. [최적화 문제 정식화](#4-최적화-문제-정식화)
5. [부문별 모델링 상세](#5-부문별-모델링-상세)
6. [입력 데이터 (`interface.xlsx`)](#6-입력-데이터-interfacexlsx)
7. [계산 흐름과 코드 구조](#7-계산-흐름과-코드-구조)
8. [분석 기능 (MGA · 다년도 · 주간 UC)](#8-분석-기능)
9. [결과물](#9-결과물)
10. [솔버와 계산 성능](#10-솔버와-계산-성능)
11. [가정과 한계](#11-가정과-한계)

---

## 1. 모형 개요

PyPSA_GESI는 **한국 전력계통을 광역 지역 단위로 나누고, 1시간 해상도로 1년(8,784시간) 동안의 수급을 비용 최소화 선형계획(LP)으로 푸는 모형**입니다. 전력망에 열·수소·전기차(EV) 부문을 결합(sector coupling)하여, 재생에너지 대량 도입 시 필요한 유연성 자원(ESS, 수전해, 히트펌프, V1G/V2G, 송전망)의 규모와 운영을 함께 산정합니다.

주요 질문 예시:

- 2030~2050년 탄소중립 경로에서 지역별로 필요한 태양광·풍력·ESS 설비량은?
- 송전망 보강이 지연되면 출력제한(curtailment)과 시스템비용은 얼마나 늘어나는가?
- 반도체 Fab·데이터센터(DC) 수요 증가와 RE100 조달 조건이 계통에 미치는 영향은?
- 전기차 충전 패턴(급속/완속), V1G·V2G 보급이 피크와 비용을 얼마나 줄이는가?

| 항목 | 내용 |
|---|---|
| 정식화 | 선형계획(LP), 설비용량(확장 가능 시)과 시간대별 운영을 동시 최적화 |
| 목적함수 | 연간화 투자비 + 운전비(연료·탄소비용 포함) 최소화 |
| 공간 | 광역 11개 권역(입력에서 선택 가능, 최대 17개 시도 코드) |
| 시간 | 1시간 × 8,784시간(2024년 달력), 연 단위 단일 최적화 |
| 에너지 캐리어 | 전력(EL), 열(H), 수소(H2), LNG, 전기차(EV) |
| 정책 제약 | CO₂ 배출 상한, 지역 RPS, DC·Fab RE100, 석탄 이용률 상한, 운영예비력 |
| 솔버 | CPLEX(Barrier, 권장) 또는 HiGHS(무료, 자동 대체) |

---

## 2. 공간·시간 해상도

### 2.1 지역(노드)

`interface.xlsx`의 `지역 선택` 시트에서 `선택` 열에 `O`를 표시한 지역이 노드가 됩니다. 기본 설정은 다음 11개 권역입니다. 일부 광역시는 인접 도와 합쳐 하나의 권역으로 다룹니다.

| 코드 | 권역 | 코드 | 권역 |
|---|---|---|---|
| BSN | 부산·울산 | GWD | 강원 |
| CBD | 충북 | ICN | 인천 |
| CND | 대전·세종·충남 | JBD | 전북 |
| GBD | 대구·경북 | JJD | 제주 |
| GGD | 서울·경기 | JND | 광주·전남 |
| GND | 경남 | | |

선택하지 않은 코드(DGU, DJN, GWJ, SEL, SJN, USN)는 기본 템플릿에서 위 권역에 포함되어 있습니다.

### 2.2 시간

- `시간 설정` 시트 A6(시작)·B6(종료)·C6(간격)으로 분석 기간을 정합니다. 기본은 2024-01-01 00:00부터 1시간 간격 1년(윤년, **8,784시간**)입니다.
- 재생에너지·부하 패턴은 8,760시간 자료입니다. 분석 기간이 더 길면 `adjust_pattern_length`가 패턴 앞부분(첫 24시간)을 뒤에 이어 붙여 길이를 맞춥니다.
- 연 1회 최적화이므로 모든 저장장치는 1년 단위로 운영되며, 연초와 연말의 상태가 이어지도록(cyclic) 설정할 수 있습니다.

---

## 3. 네트워크 구성요소

각 지역 `R`에는 캐리어별 버스가 하나씩 생깁니다: `R_EL`(전력), `R_H`(열), `R_H2`(수소), `R_LNG`(가스), `R_EV`(전기차 배터리). 저장장치 내부 버스(ESS, PHS, 열저장)도 별도로 둡니다.

기본 템플릿(11개 권역)의 규모는 다음과 같습니다.

- 버스 107, 발전기 153, 링크 162, 저장 74, AC 선로 37, 부하 99
- 시간: 8,784시간

```mermaid
flowchart LR
  subgraph Region["지역 R"]
    EL((R_EL 전력))
    H((R_H 열))
    H2((R_H2 수소))
    EV((R_EV 전기차))
    LNG((R_LNG 가스))
  end
  PV[태양광 PV] --> EL
  WT[풍력 WT] --> EL
  NU[원자력·석탄·수력] --> EL
  LNG -->|LNG 발전| EL
  LNG -->|CHP| EL
  LNG -->|CHP| H
  EL -->|히트펌프 HP| H
  EL -->|수전해| H2
  H2 -->|연료전지| EL
  EL -->|EV 충전기 V1G| EV
  EV -->|V2G| EL
  EL <-->|ESS 충·방전| ESS[(ESS)]
  H <-->|열저장| HS[(열저장)]
  H2 <--> H2S[(수소저장)]
  EL --- D1[전력·DC·Fab 수요]
  H --- D2[열 수요]
  EV --- D3[주행 수요]
  EL <-->|AC 선로 / HVDC| OTHER((다른 지역 EL))
```

### 3.1 구성요소 목록 (`인터페이스` 시트 C1:N24)

| 구분 | 이름 | PyPSA 컴포넌트 | 설명 |
|---|---|---|---|
| 발전 | PV, WT | Generator | 시간별 이용률 패턴(`renewable_patterns`) 적용, 확장 가능 |
| | LNG, Nuclear, Coal, Hydro | Generator | 연료비·탄소비용 반영, 석탄은 이용률 상한(B41) |
| | DR | Generator | 수요반응(가상 발전), 연간 발동 60시간 이내 |
| 저장 | ESS | Store | 전력 저장(MWh), 충·방전은 별도 Link |
| | H2_Storage, H_Storage | Store | 수소 저장, 열 저장 |
| | Pumped | Store + Link | 양수: `R_PHS` 저장(MW × 지속시간) + `Pumped_Ch/Disch` 링크 |
| | EV_DSM | Store | 전기차 배터리 집합(V1G·V2G 대상) |
| 변환 | Electrolyser | Link | EL → H2 |
| | HP | Link | EL → H (COP 반영) |
| | CHP | Link | LNG → EL + H (다중 출력) |
| | EV_Charger, EV_V2G | Link | EL ↔ EV |
| | ESS_Ch / ESS_Disch | Link | ESS 충전·방전(PCS) |
| | Heat_Ch / Heat_Disch | Link | 열저장 충·방전 |
| | Fuelcell | Link | H2 → EL |
| | HVDC | Link | 지역 간 직류 연계 |
| 수요 | Demand_EL, Demand_H, Demand_H2, Demand_EV, Demand_DC, Demand_Fab | Load | 연간 수요 × 시간 패턴 |
| 송전 | 지역 간 AC 선로 | Line | `지역간 연결` 시트, 연도별 용량 |

### 3.2 보조 공급(페널티 발전기)

계산이 항상 해를 갖도록 비싼 보조 공급원을 둡니다. 결과에서 이 값이 0보다 크면 해당 버스의 공급이 부족하다는 신호입니다.

- **열 Fallback**: 열 수요 형상에 비례한 상한(φ × 열수요)으로 공급
- **수소 Fallback**: 높은 한계비용(1e5)으로 수소 공급
- **EV / 전력 Slack(Failsafe)**: 발전기가 없는 버스에만 추가

시스템비용을 집계할 때(MGA 포함)는 이 페널티 비용을 목적함수에서 뺍니다.

---

## 4. 최적화 문제 정식화

### 4.1 목적함수

$$
\min \; \sum_{c \in \text{ext}} \text{capital\_cost}_c \cdot \text{Cap}_c \;+\; \sum_{t}\sum_{g} w_t \cdot \text{mc}_g \cdot p_{g,t}
$$

- `Cap`: 확장 가능 설비의 용량(p_nom / e_nom / s_nom), 연간화 투자비 반영
- `mc`: 한계비용 = 연료비 + 변동운전비 + 배출계수 × 탄소가격(`입력시트` B2:C2, B3)
- `w_t`: 스냅샷 가중치(1시간)
- 비용 단위는 천원입니다(1e9 = 1조원).

### 4.2 기본 제약 (PyPSA 표준)

- 버스별 시간대 수급 균형(키르히호프 전류법칙)
- 발전·변환 설비 용량 × 시간별 가용률 상한
- 저장장치 에너지 수지, 충·방전 효율
- AC 선로 선형 조류(KVL), 선로 열용량 상한(`s_nom × s_max_pu`)

### 4.3 추가 제약 (`optimize_network`의 extra_functionality)

| 제약 이름 | 내용 | 입력 위치 |
|---|---|---|
| `CO2-generators-and-links` | 발전기 + 링크(CHP 등) 합산 연간 CO₂ 배출 ≤ 상한 | `constraints` CO2_limit, 25~26행(연도별 경로) |
| `RPS-<지역>` | 지역별 재생에너지 의무 비율 | `constraints` RPS_<지역> |
| `DC_Fab_RE_Annual`, `DC_Fab_Link_Annual_Share` | DC·Fab 수요의 RE100 조달(연간) | `입력시트` B24, `constraints` DC_Fab_link |
| `Coal-CF-cap` | 석탄 연간 이용률 상한 | `입력시트` B41 |
| `ESS-PCS-*` | ESS 충전·방전 PCS 용량 동일, ESS 시간(MWh/MW) 연동 | B57, B58 |
| `Operating-reserve`, `Reserve-headroom-*`, `Reserve-energy` | 운영예비력: 부하 %·변동성재생 %·상정사고 MW. 저장장치 방전 여유와 잔량으로 충당 | B60:B62 |
| `HP-annual-energy` | 히트펌프 연간 전력소비 = 목표(TWh) | B48 |
| `Electrolyser-annual-energy` | 수전해 연간 전력소비 = 목표(TWh) | B49 |
| `Electrolyser-min-FLH-*` | 수전해 최소 전부하시간 | B59 |
| `H2-general-demand`, `H2-fuelcell-max` | 생산 수소 중 일반수요 비율, 연료전지 사용 상한 | D59 |
| `DR-annual-limit-*` | 수요반응 연간 발동 에너지 ≤ 용량 × 60시간 | 코드 상수 `DR_ANNUAL_HOURS` |
| `MGA-budget`, `MGA-capacity` | MGA 단계별 제약 (8장) | B51 |

---

## 5. 부문별 모델링 상세

### 5.1 재생에너지

- 지역별 PV·WT 시간 이용률 패턴(`renewable_patterns`)을 사용하며, 연간 발전량 보정 계수(`입력시트` B28, B33:E34)로 이용률을 조정할 수 있습니다.
- **재생에너지 잠재량 상한**: B42=Y이면 `RE잠재량` 시트의 지역별 잠재량 × B43 비율을 확장 상한으로 둡니다.
- 출력제한량은 `가용 발전량 − 실제 발전량`으로 계산해 `RE_Curtailment_*` 시트에 저장합니다.

### 5.2 저장장치(ESS)

- 에너지(Store)와 충·방전(Link)을 분리합니다. `ESS-PCS` 제약으로 충전 용량과 방전 용량을 같게 묶습니다.
- ESS 지속시간(B57, 시간)과 저장부 비용 비중(B58)으로 에너지·출력 비용을 나눕니다. ESS 가격지표는 B36에서 고릅니다.

### 5.3 열 부문

- 열 수요는 CHP, 히트펌프(HP), 열저장(H_Storage)이 공급합니다.
- HP 연간 전력소비 목표(B48, TWh)를 주면 등식 제약으로 고정합니다.
- 공급이 모자라면 열 Fallback이 메웁니다(3.2절).

### 5.4 수소 부문

- 수전해(EL → H2), 수소저장, 연료전지(H2 → EL)로 구성합니다.
- 수전해 연간 전력소비(B49), 최소 전부하시간(B59), 일반수요 비율(D59)을 정할 수 있습니다.
  - 생산 수소 중 일반수요 비율만큼은 수소 수요처(`H2_General`)로 보냅니다.
  - 나머지 범위 안에서 연료전지 발전에 씁니다.

### 5.5 전기차(EV)

EV 수요는 **급속 70% / 완속 30%**로 나누고, 각각 다른 충전 패턴을 적용합니다. 패턴은 `load_patterns` 시트에 있으며, F열이 급속(`EV_Charging_fast`), G열이 완속(`EV_Charging_slow`)입니다.

- **고정 충전**(`입력시트` B38 = Y):
  - 하루 단위 정규화 패턴 \(\hat F(t)\), \(\hat G(t)\)로 충전 전력을 정합니다.
  - 매일 같은 70:30 비율을 씁니다.

$$
P^{\text{fixed}}(t) = \frac{E^{\text{drive}}_{\text{day}}}{\eta} \Big[\,0.7\,\hat F(t) + (0.3 - s)\,\hat G(t)\Big]
$$

- **V1G(스마트 충전)**:
  - 비율 \(s\)(C38)는 **완속 몫에서만** 떼어냅니다. 따라서 \(s\)는 최대 30%입니다.
  - V1G 몫은 모형이 충전 시점을 정하며, 충전기 용량은 \(s \times \max(\text{일 수요} \times \hat G)\)로 잡습니다.
- **V2G**(B39 = Y):
  - 출발 시각(B40), 출발 시 SOC(C40), 플러그인 가용률 최대·평균(B44/C44)을 반영합니다.
  - 차량에서 계통으로 방전할 수 있습니다.
  - 가용 시간 패턴은 급속+완속 합산 충전 패턴의 반대 형상으로 만듭니다.

### 5.6 송전망

- 지역 간 AC 선로는 `지역간 연결` 시트의 연도별 용량을 쓰며, 선형 조류(KVL)를 따릅니다. HVDC는 Link로 표현합니다.
- **송전망 지연**: `입력시트` B10의 배수를 신규 선로 용량에 곱합니다.
- **선로 유연운영**(`인터페이스_1` 6~51행, 회랑별 E53:F75):
  - 선로마다 기본용량, 유연 최대용량(`s_nom_flex`), 연간 허용시간(`time_limit`), 수전지역을 정합니다.
  - 수전지역 부하 상위 `time_limit` 시간에만 최대용량을 허용하고, 나머지 시간은 기본용량으로 제한합니다(`lines_t.s_max_pu` 시계열).

### 5.7 데이터센터(DC)·반도체 Fab

- `Demand_DC`, `Demand_Fab`은 별도 부하이며, 수요 비율은 C45/C46으로 조정합니다.
- RE100 조건(B24)을 켜면 연간 단위로 DC·Fab 수요만큼 재생에너지를 조달하도록 제약합니다.

---

## 6. 입력 데이터 (`interface.xlsx`)

사용자가 직접 편집하는 파일은 `interface.xlsx` 하나입니다. 실행하면 `integrated_input_data.xlsx`(PyPSA 컴포넌트 표)가 자동으로 생성되고 갱신됩니다.

### 6.1 주요 시트

| 시트 | 내용 |
|---|---|
| `인터페이스` | 지역 × 설비 용량표(C1:N24), 지역별 수요(25행~), 연도·시나리오 선택(B1) |
| `인터페이스_1` | 선로 유연운영 설정 |
| `입력시트` | 정책·기술 옵션 (6.2절) |
| `constraints` | CO₂ 상한, RPS, DC·Fab 연계, 연도별 CO₂ 경로 |
| `지역 선택` | 분석 지역 선택(O 표시) |
| `시간 설정` | 분석 기간과 간격 |
| `지역간 연결`, `지역간 연결(~2038)` | 선로 목록, 연도별 용량 |
| `renewable_patterns` | 지역별 PV·WT 시간 이용률 |
| `load_patterns`, `regional_load_patterns` | 수요 시간 패턴(전력·열·EV 급속/완속 등) |
| `지역_<코드>` | 지역별 설비 상세(효율, 비용, 최소·최대 용량, 확장 여부) |
| `RE잠재량`, `RE잠재량_REF` | 지역별 재생에너지 잠재량 |
| `★Unit Cost Projection` | 연도별 설비 단가 전망 |
| `Coal_DB` | 석탄 호기별 정보 |
| `시나리오_*` | 연도·시나리오별 설비·수요 경로 |

### 6.2 `입력시트` 옵션 요약

| 셀 | 의미 |
|---|---|
| B2:C2 | 배출계수 |
| B3 | 탄소가격 |
| B8 | 섹터커플링 사용 |
| B10 | 송전망 지연 배수 |
| B24 | DC·Fab RE100 |
| B28, B33:E34 | PV·WT 발전량 보정 |
| B36 | ESS 가격지표 |
| B38 / C38 | EV 고정 충전패턴(Y) / V1G 비율(%) |
| B39 | V2G 사용(Y/N) |
| B40 / C40 | V2G 출발 시각 / 출발 SOC |
| B41 | 석탄 이용률 상한 |
| B42 / B43 | RE 잠재량 상한 사용(Y) / 반영 비율 |
| B44 / C44 | 플러그인 가용률 최대 / 평균 |
| C45 / C46 | DC / Fab 수요 비율(%) |
| B48 | 히트펌프 연간 전력소비(TWh) |
| B49 | 수전해 연간 전력소비(TWh) |
| B51 | MGA 비용 증가 허용률(%) — 빈칸이면 MGA 미실행 |
| B57 / B58 | ESS 지속시간(h) / 저장부 비용 비중 |
| B59 / D59 | 수전해 최소 전부하시간 / 수소 일반수요 비율 |
| B60 / B61 / B62 | 운영예비력: 부하 % / 변동성재생 % / 상정사고 MW |

---

## 7. 계산 흐름과 코드 구조

```mermaid
flowchart TD
  A[interface.xlsx] -->|ensure_integrated_input<br/>src/process_regional_excel.py| B[integrated_input_data.xlsx]
  B -->|read_input_data<br/>standardize_bus_names_in_input| C[입력 DataFrame]
  C -->|create_network| D[PyPSA Network]
  D -->|optimize_network<br/>extra_functionality 제약| E{최적해?}
  E -->|예| F[save_results<br/>xlsx · nc · 그림]
  E -->|아니오| G[_diagnose_infeasibility]
  F -->|B51 지정 시| H[run_mga_option]
  F --> I[carryover_sheet.py<br/>다음 연도 승계 입력]
```

| 파일 | 역할 |
|---|---|
| `PyPSA_GUI.py` | 모형 본체: 입력 읽기, 네트워크 생성, 제약 추가, 최적화, 결과 저장, MGA, 다년도, 주간 UC |
| `src/process_regional_excel.py` | `interface.xlsx`의 지역 시트를 PyPSA 컴포넌트 표로 변환 |
| `src/regional_selector.py`, `src/regional_data_manager.py` | 지역 선택·데이터 관리 |
| `src/create_integrated_data*.py` | 통합 입력 파일 생성 보조 |
| `src/korea_map.py` | 지역 지도 시각화(시도 경계 shapefile 필요, 선택 사항) |
| `visualize_results.py` | 결과 그림(발전 믹스, 저장장치, 선로 조류 등) |
| `carryover_sheet.py` | 결과(.nc)에서 다음 연도 최소용량 승계표 생성 |
| `analysis_window_viewer.py`, `analysis_window_core.py` | 결과 폴더 시계열 뷰어(GUI) |
| `compare_results_viewer.py`, `compare_results.py` | 여러 결과 비교 뷰어(GUI) |
| `PyPSA_Analysis.spec`, `build_exe.bat`, `rthooks/` | PyInstaller 실행파일 빌드(HiGHS 사용) |

---

## 8. 분석 기능

### 8.1 MGA (Modeling to Generate Alternatives)

비용 최적해 근처에서 **재생에너지 신규 설비를 최소화하는 대안**을 찾습니다. `입력시트` B51에 비용 증가 허용률 ε(%)을 넣으면, 기준해(B0)를 구한 뒤 두 단계를 더 실행합니다.

1. **1단계**
   - 조건: 시스템비용 ≤ (1+ε)·C_B0, 그리고 보조공급량 ≤ B0 공급량
   - 목적: Σ PV·WT 신규용량 최소화
   - 결과로 최소 신규용량 K*를 얻습니다.
2. **2단계**
   - 조건: PV·WT 신규용량 ≤ K*
   - 목적: 원래 비용 최소화
   - 이 결과를 저장합니다.

결과는 `results/<시각>_B0`, `results/<시각>_MGA-<ε>` 폴더에 저장됩니다.

### 8.2 다년도 순차 분석

`run_multi_year_sequence(years, carryover=True)`는 연도별 시나리오를 차례로 적용해 실행합니다. 앞 연도의 최적 설비용량은 다음 연도의 최소용량으로 넘깁니다.

`carryover_sheet.py`를 쓰면 결과 네트워크 하나로 승계 입력표를 따로 만들 수 있습니다.

```bash
python carryover_sheet.py results/<폴더>/optimization_result_<시각>.nc --year 2035
```

### 8.3 주간 단위 기동정지(UC)

1년 전체는 `committable=False`(LP)로 풉니다. 이후 특정 주(1~52)에 대해서만 `committable=True`로 기동정지 분석을 추가할 수 있습니다(`_run_week_uc_analysis`). 이 기능은 현재 `main()`에서 비활성화되어 있습니다.

---

## 9. 결과물

실행할 때마다 `results/<YYYYMMDD_HHMMSS>/` 폴더가 생깁니다.

| 파일 | 내용 |
|---|---|
| `optimization_result_<시각>.xlsx` | 요약과 상세 시트 |
| `optimization_result_<시각>.nc` | PyPSA 네트워크 전체(재계산·후처리용) |
| `optimization_result_<시각>_*.csv` | 발전량, 부하, 저장, 선로 이용, 최종에너지, 지역 수급 등 |
| `optimization_result_<시각>_stats.json` | 주요 통계 |
| `*.png` | 발전 믹스, 지역 수급, 저장장치, 선로 조류 등 그림 |

엑셀 주요 시트:

- `Summary`, `Generator_Info`, `Link_Info`, `Storage_Info`, `Bus_Info`, `Line_Info`
- `Generator_Output`, `Link_Flow`, `Line_Flow`, `Corridor_Line_Flow`, `Storage_Power`, `Storage_Energy`, `Hourly_Loads`
- `National_*`(전국 합계 시계열)
- `Regional_PowerBalance`, `FinalEnergy_Supply(_ByRegion)`, `Hydrogen_Balance`
- `RE_Curtailment_Summary`, `RE_Curtailment_Timeseries`
- `Generator_Output_Coal`(호기별)

결과 폴더는 `Analysis_Window_Viewer.bat`(시계열 탐색)과 `Compare_Results.bat`(여러 결과 비교)으로 열 수 있습니다.

---

## 10. 솔버와 계산 성능

- 솔버는 자동으로 고릅니다. **CPLEX → HiGHS → GLPK** 순서로 찾으며, exe로 실행하면 HiGHS를 씁니다.
- CPLEX 설정:
  - Barrier 내부점법(`lpmethod=4`)으로 풀고 crossover는 생략합니다(`solutiontype=2`).
  - 수렴 기준은 `barrier.convergetol=1e-6`이며, 환경변수 `PYPSA_CPLEX_CONVERGETOL`로 바꿀 수 있습니다.
  - 수렴하지 못하면 `barrier.algorithm=1`로 다시 시도합니다.
- 11개 권역 × 8,784시간 문제 기준 소요 시간(참고, 32스레드 PC):
  - CPLEX Barrier 단계만 약 8~12분이 걸립니다.
  - 네트워크 생성과 결과 저장까지 포함하면 1회에 20~30분 정도입니다.
  - 메모리는 32 GB 이상을 권장합니다.
  - HiGHS는 몇 배 더 오래 걸릴 수 있습니다.

---

## 11. 가정과 한계

- **완전 예견(perfect foresight)**: 1년 전체의 수요와 재생에너지 출력을 미리 안다고 가정합니다.
- **권역 내 단일 노드(copper plate)**: 권역 안의 송배전 제약은 반영하지 않습니다.
- **선형화**: 기동정지, 최소출력, 램프 제약은 기본적으로 다루지 않습니다(주간 UC 옵션 제외). 대형 발전기는 연속변수로 표현합니다.
- **단일 기상연도**: 재생에너지 패턴은 1개 연도 자료를 씁니다. 기상연도에 따른 변동성은 별도 민감도 분석이 필요합니다.
- **보조공급**: 결과에 Fallback·Slack 공급이 나타나면 입력 용량이 부족하다는 뜻이므로 해석 전에 확인해야 합니다.
